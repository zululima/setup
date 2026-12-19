//! Packages, against a local copy of the OSV database of package holes.
//!
//! STATE/osv.sqlite holds the whole database of each ecosystem in use, so no package name or
//! version leaves the machine: the downloads tell OSV only which ecosystems are in use.

use std::collections::hash_map::Entry;
use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::fs::File;
use std::io::Read;

use chrono::NaiveDateTime;
use rusqlite::{Connection, OptionalExtension, params};
use serde::{Deserialize, Serialize};
use serde_json::Value;

use crate::feeds::{RANKS, Status};
use crate::list::Package;
use crate::tools::*;
use crate::{Item, Kind};

const OSV: &str = "https://osv-vulnerabilities.storage.googleapis.com";

#[derive(PartialEq, Eq, PartialOrd, Ord, Clone, Debug)]
enum Id {
    Number(u64),
    Word(String, u64),
}

/// What follows the numbers, in the order that versions with the same numbers come out.
#[derive(PartialEq, Eq, PartialOrd, Ord, Clone, Debug)]
enum Tail {
    Before(Vec<Id>),
    Release,
    Patch(Vec<u64>),
}

/// Sorts versions as semver does, and Composer's beta1 and patch forms.
#[derive(PartialEq, Eq, PartialOrd, Ord, Clone, Debug)]
pub struct Version([u64; 6], Tail);

impl Version {
    /// None for a branch, such as dev-main.
    pub fn parse(text: &str) -> Option<Version> {
        let text = text.trim().trim_start_matches(['v', 'V', '=']);
        let text = text.split('+').next().unwrap_or_default();
        let core = re!(r"^[0-9]+(\.[0-9]+)*").find(text)?;
        let mut numbers = [0; 6];
        for (slot, n) in numbers.iter_mut().zip(core.as_str().split('.')) {
            *slot = int(n);
        }
        let rest = text[core.end()..]
            .trim_start_matches(['-', '.', '_'])
            .to_lowercase();
        let tail = if rest.is_empty() {
            Tail::Release
        } else if re!(r"^(p|pl|patch)[.-]?[0-9]*$").is_match(&rest) {
            Tail::Patch(crate::tools::numbers(&rest))
        } else {
            Tail::Before(rest.split('.').map(Version::id).collect())
        };
        Some(Version(numbers, tail))
    }

    fn id(part: &str) -> Id {
        let c = re!(r"^([^0-9]*)([0-9]*)")
            .captures(part)
            .expect("matches any text");
        let word = match &c[1] {
            "" if !c[2].is_empty() => return Id::Number(int(&c[2])),
            "a" => "alpha",
            "b" => "beta",
            "dev" => "!dev",
            other => other,
        };
        Id::Word(word.into(), if c[2].is_empty() { 0 } else { int(&c[2]) })
    }
}

/// The part of an OSV entry that one package's versions are compared with.
#[derive(Serialize, Deserialize, Default)]
struct Hit {
    #[serde(rename = "r")]
    ranges: Vec<Vec<(String, String)>>,
    #[serde(rename = "v")]
    versions: Vec<String>,
    #[serde(rename = "c")]
    cap: Option<String>,
}

#[derive(Serialize, Deserialize)]
struct Info {
    #[serde(rename = "s")]
    summary: String,
    rank: String,
    #[serde(rename = "a")]
    aliases: Vec<String>,
    #[serde(rename = "p")]
    published: String,
}

impl Hit {
    /// None when the version is safe, else the first fixed version after it, if there is one.
    fn affects(&self, version: &str) -> Option<Option<String>> {
        let v = Version::parse(version)?;
        if self
            .versions
            .iter()
            .any(|x| x == version.trim_start_matches('v'))
        {
            return Some(None);
        }
        self.ranges
            .iter()
            .find_map(|events| self.inside(&v, events))
    }

    fn inside(&self, v: &Version, events: &[(String, String)]) -> Option<Option<String>> {
        let mut events: Vec<_> = events
            .iter()
            .map(|(kind, at)| (Version::parse(at), kind.as_str(), at))
            .collect();
        events.sort_by(|a, b| a.0.cmp(&b.0));
        let (mut inside, mut fix) = (false, None);
        for (key, kind, at) in events {
            let Some(key) = key else { continue };
            match kind {
                "introduced" => inside = inside || at == "0" || *v >= key,
                "fixed" if *v >= key => inside = false,
                "last_affected" if *v > key => inside = false,
                "fixed" if inside && fix.is_none() => fix = Some(at.clone()),
                _ => {}
            }
        }
        if inside
            && fix.is_none()
            && let Some(c) = self
                .cap
                .as_deref()
                .and_then(|c| re!(r"^(<=?)\s*(.*)").captures(c))
            && let Some(key) = Version::parse(&c[2])
        {
            inside = *v < key || &c[1] == "<=" && *v == key;
        }
        inside.then_some(fix)
    }
}

pub struct Osv {
    db: Connection,
}

impl Osv {
    pub fn open() -> Res<Osv> {
        let db = Connection::open(STATE.join("osv.sqlite"))?;
        db.execute_batch(
            "CREATE TABLE IF NOT EXISTS synced (eco TEXT PRIMARY KEY, upto TEXT);
             CREATE TABLE IF NOT EXISTS entry
               (eco TEXT, id TEXT, modified TEXT, info TEXT, PRIMARY KEY (eco, id)) WITHOUT ROWID;
             CREATE TABLE IF NOT EXISTS hit (eco TEXT, name TEXT, id TEXT, data TEXT);
             CREATE INDEX IF NOT EXISTS hit_name ON hit (eco, name);
             CREATE INDEX IF NOT EXISTS hit_id ON hit (eco, id);",
        )?;
        Ok(Osv { db })
    }

    /// The change time of the newest entry held, or None before the first load.
    pub fn synced(&self, eco: &str) -> Res<Option<String>> {
        let mut find = self
            .db
            .prepare_cached("SELECT upto FROM synced WHERE eco = ?")?;
        Ok(find.query_row([eco], |r| r.get(0)).optional()?)
    }

    fn mark(&self, eco: &str) -> Res<()> {
        self.db.execute(
            "REPLACE INTO synced SELECT ?1, max(modified) FROM entry WHERE eco = ?1",
            [eco],
        )?;
        Ok(())
    }

    fn add(&self, eco: &str, doc: &Value) -> Res<()> {
        let field = |key: &str| {
            doc[key]
                .as_str()
                .ok_or_else(|| format!("an OSV entry has no {key}"))
        };
        let (id, modified) = (field("id")?, field("modified")?);
        self.db
            .prepare_cached("DELETE FROM hit WHERE eco = ? AND id = ?")?
            .execute([eco, id])?;
        let affected = doc["affected"]
            .as_array()
            .filter(|_| doc["withdrawn"].is_null());
        let mut added = BTreeSet::new();
        for a in affected.into_iter().flatten() {
            let own = &a["database_specific"];
            let Some(name) = a["package"]["name"].as_str() else {
                continue;
            };
            if a["package"]["ecosystem"] != eco
                || matches!(
                    own["informational"].as_str(),
                    Some("unmaintained" | "notice")
                )
            {
                continue;
            }
            let folded = matches!(eco, "Packagist" | "SwiftURL");
            let name = if folded {
                name.to_lowercase()
            } else {
                name.to_string()
            };
            let ranges = a["ranges"]
                .as_array()
                .into_iter()
                .flatten()
                .filter(|r| r["type"] != "GIT");
            let events = |r: &Value| {
                let events = r["events"]
                    .as_array()
                    .into_iter()
                    .flatten()
                    .filter_map(Value::as_object)
                    .flatten();
                events
                    .filter_map(|(kind, at)| Some((kind.clone(), at.as_str()?.to_string())))
                    .collect()
            };
            let ranges: Vec<_> = ranges.map(events).collect();
            let versions = a["versions"]
                .as_array()
                .filter(|_| ranges.is_empty())
                .into_iter()
                .flatten();
            let hit = Hit {
                versions: versions
                    .filter_map(|v| v.as_str().map(String::from))
                    .collect(),
                cap: own["last_known_affected_version_range"]
                    .as_str()
                    .map(String::from),
                ranges,
            };
            let row = (name, serde_json::to_string(&hit)?);
            if !added.contains(&row) {
                let mut insert = self
                    .db
                    .prepare_cached("INSERT INTO hit VALUES (?, ?, ?, ?)")?;
                insert.execute(params![eco, row.0, id, row.1])?;
                added.insert(row);
            }
        }
        let details = doc["details"].as_str().unwrap_or_default().trim();
        let first_line: String = details
            .lines()
            .next()
            .unwrap_or_default()
            .chars()
            .take(200)
            .collect();
        let rank = doc["database_specific"]["severity"]
            .as_str()
            .unwrap_or("-")
            .to_lowercase()
            .replace("moderate", "medium");
        let aliases = doc["aliases"].as_array().into_iter().flatten();
        let info = Info {
            summary: doc["summary"]
                .as_str()
                .filter(|s| !s.is_empty())
                .map_or(first_line, String::from),
            rank: match id.starts_with("MAL-") {
                true => "critical".into(),
                false => Some(rank)
                    .filter(|r| RANKS.contains(&r.as_str()))
                    .unwrap_or("-".into()),
            },
            aliases: aliases
                .filter_map(|a| a.as_str().map(String::from))
                .collect(),
            published: doc["published"].as_str().unwrap_or(modified).into(),
        };
        let mut replace = self
            .db
            .prepare_cached("REPLACE INTO entry VALUES (?, ?, ?, ?)")?;
        replace.execute(params![eco, id, modified, serde_json::to_string(&info)?])?;
        Ok(())
    }

    fn load_all(&self, eco: &str) -> Res<()> {
        let folder = Folder::new()?;
        let file = folder.0.join("all.zip");
        curl(
            &format!("{OSV}/{eco}/all.zip"),
            &["-o", &file.display().to_string()],
            1500,
        )?;
        let mut zip = zip::ZipArchive::new(File::open(&file)?)?;
        let all = self.db.unchecked_transaction()?;
        self.db.execute("DELETE FROM entry WHERE eco = ?", [eco])?;
        self.db.execute("DELETE FROM hit WHERE eco = ?", [eco])?;
        let mut text = Vec::new();
        for i in 0..zip.len() {
            text.clear();
            zip.by_index(i)?.read_to_end(&mut text)?;
            self.add(eco, &serde_json::from_slice(&text)?)?;
        }
        self.mark(eco)?;
        Ok(all.commit()?)
    }

    /// Loads the whole ecosystem once, then only the entries changed since.
    pub fn sync(&self, eco: &str) -> Res<()> {
        let Some(upto) = self.synced(eco)? else {
            return self.load_all(eco);
        };
        let mut size = 65536;
        let changed = loop {
            let body = curl(
                &format!("{OSV}/{eco}/modified_id.csv"),
                &["-r", &format!("0-{}", size - 1)],
                30,
            )?;
            let text = String::from_utf8_lossy(&body);
            let whole = text.rsplit_once('\n').map_or("", |(lines, _)| lines);
            let rows: Option<Vec<_>> = whole.lines().map(|l| l.split_once(',')).collect();
            let unreadable = || format!("the list of changes of {eco} cannot be read");
            let rows = rows.filter(|r| !r.is_empty()).ok_or_else(unreadable)?;
            let mut changed = vec![];
            for (at, id) in &rows {
                let mut held = self
                    .db
                    .prepare_cached("SELECT modified FROM entry WHERE eco = ? AND id = ?")?;
                let held: Option<String> = held.query_row([eco, id], |r| r.get(0)).optional()?;
                if held.as_deref() != Some(at) && re!("^[A-Za-z0-9][A-Za-z0-9-]*$").is_match(id) {
                    changed.push(id.to_string());
                }
            }
            if changed.len() > 1000 {
                return self.load_all(eco);
            }
            // Two days of overlap, since an entry can be published after a newer one.
            if body.len() < size || moment(&upto)? - moment(rows[rows.len() - 1].0)? >= 2 * DAY {
                break changed;
            }
            size *= 4;
        };
        if changed.is_empty() {
            return Ok(());
        }
        let urls: Vec<_> = changed
            .iter()
            .map(|id| format!("{OSV}/{eco}/{id}.json"))
            .collect();
        let bodies: Vec<_> = curl_all(&urls)?.into_iter().flatten().collect();
        let all = self.db.unchecked_transaction()?;
        for body in &bodies {
            self.add(eco, &serde_json::from_slice(body)?)?;
        }
        self.mark(eco)?;
        all.commit()?;
        if bodies.is_empty() {
            return Err(format!(
                "none of the {} changed entries of {eco} could be read",
                changed.len()
            )
            .into());
        }
        Ok(())
    }

    fn entries(&self, eco: &str, name: &str) -> Res<Vec<(String, Hit, Info)>> {
        let mut find = self.db.prepare_cached(
            "SELECT hit.id, data, info FROM hit JOIN entry USING (eco, id) WHERE eco = ? AND name = ?",
        )?;
        let rows = find.query_map([eco, name], |r| {
            Ok((r.get(0)?, r.get::<_, String>(1)?, r.get::<_, String>(2)?))
        })?;
        rows.map(|row| {
            let (id, hit, info) = row?;
            Ok((
                id,
                serde_json::from_str(&hit)?,
                serde_json::from_str(&info)?,
            ))
        })
        .collect()
    }

    /// The holes in the installed packages, one finding per hole, package and entry of the list.
    pub fn find(&self, packages: &[Package]) -> Res<Vec<Item>> {
        let mut looked = HashMap::new();
        for p in packages {
            if let Entry::Vacant(new) = looked.entry((p.eco, &p.name)) {
                new.insert(self.entries(p.eco, &p.name)?);
            }
        }
        let mut found: BTreeMap<_, Vec<Found>> = BTreeMap::new();
        for p in packages {
            for (id, hit, info) in &looked[&(p.eco, &p.name)] {
                if let Some(fix) = hit.affects(&p.version) {
                    found
                        .entry((&p.service, p.eco, &p.name))
                        .or_default()
                        .push(Found {
                            id,
                            info,
                            package: p,
                            fix,
                        });
                }
            }
        }
        let mut items = vec![];
        for ((service, eco, name), mut hits) in found {
            hits.sort_by_key(|h| (crate::rank(&h.info.rank), h.id));
            // One hole can have a GitHub and a RustSec or Drupal entry.
            let mut groups: Vec<(BTreeSet<&str>, Vec<Found>)> = vec![];
            for h in hits {
                let ids = || h.info.aliases.iter().chain([h.id]).map(String::as_str);
                match groups
                    .iter_mut()
                    .find(|(known, _)| ids().any(|id| known.contains(id)))
                {
                    Some((known, same)) => {
                        known.extend(ids());
                        same.push(h);
                    }
                    None => groups.push((ids().collect(), vec![h])),
                }
            }
            for (ids, hits) in groups {
                let Found { id, info, .. } = &hits[0];
                let (mut versions, mut fixes) =
                    (BTreeMap::<_, BTreeSet<_>>::new(), BTreeMap::new());
                for h in &hits {
                    let version = &h.package.version;
                    versions
                        .entry(version.clone())
                        .or_default()
                        .insert(h.package.file.clone());
                    let known = fixes.entry(version.clone()).or_insert(None);
                    *known = h.fix.clone().or(known.take());
                }
                items.push(Item {
                    keys: ids
                        .iter()
                        .map(|i| format!("{i}#{service}#{name}"))
                        .collect(),
                    epoch: moment(&info.published)?,
                    group: eco.into(),
                    kind: Kind::Package,
                    rank: info.rank.clone(),
                    status: Status::Yes,
                    service: service.clone(),
                    text: one_line(&info.summary),
                    url: match id.starts_with("GHSA-") {
                        true => format!("https://github.com/advisories/{id}"),
                        false => format!("https://osv.dev/vulnerability/{id}"),
                    },
                    place: String::new(),
                    package: name.clone(),
                    versions,
                    fixes,
                    dev: hits.iter().all(|h| h.package.dev),
                });
            }
        }
        Ok(items)
    }
}

struct Found<'a> {
    id: &'a String,
    info: &'a Info,
    package: &'a Package,
    fix: Option<String>,
}

fn moment(text: &str) -> Res<i64> {
    let text = text.get(..19).ok_or_else(|| format!("{text} is no time"))?;
    Ok(NaiveDateTime::parse_from_str(text, "%Y-%m-%dT%H:%M:%S")?
        .and_utc()
        .timestamp())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn versions_sort_in_the_order_they_come_out() {
        let order = [
            "1.0.0-dev",
            "1.0.0-alpha",
            "1.0.0-alpha.1",
            "1.0.0-alpha.beta",
            "1.0.0-beta.2",
            "1.0.0-beta.11",
            "1.0.0-beta2",
            "1.0.0-beta10",
            "1.0.0-rc.1",
            "1.0.0",
            "1.0.0-p1",
            "1.0.1",
            "1.10",
            "2",
        ];
        for pair in order.windows(2) {
            assert!(
                Version::parse(pair[0]) < Version::parse(pair[1]),
                "{pair:?}"
            );
        }
        assert_eq!(Version::parse("v1.2+build"), Version::parse("1.2.0"));
        assert_eq!(Version::parse("dev-main"), None);
    }

    #[test]
    fn a_range_names_the_fix_after_the_version() {
        let event = |kind: &str, at: &str| (kind.to_string(), at.to_string());
        let ranges = vec![vec![
            event("introduced", "0"),
            event("fixed", "1.2.0"),
            event("introduced", "2.0.0"),
            event("fixed", "2.1.0"),
        ]];
        let hit = Hit {
            ranges,
            ..Hit::default()
        };
        assert_eq!(hit.affects("1.1.9"), Some(Some("1.2.0".into())));
        assert_eq!(hit.affects("1.2.0"), None);
        assert_eq!(hit.affects("2.0.5"), Some(Some("2.1.0".into())));
        assert_eq!(hit.affects("dev-main"), None);
    }

    #[test]
    fn a_range_with_no_end_stops_at_the_last_known_version() {
        let ranges = vec![vec![("introduced".into(), "0".into())]];
        let hit = Hit {
            ranges,
            cap: Some("<= 3.1.0".into()),
            ..Hit::default()
        };
        assert_eq!(hit.affects("3.1.0"), Some(None));
        assert_eq!(hit.affects("3.1.1"), None);
    }
}
