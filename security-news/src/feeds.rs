//! The advisories of what runs beside the packages, and which of them touch a version.

use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::process::Command;

use chrono::{DateTime, NaiveDate, NaiveTime};
use serde::{Deserialize, Serialize};
use serde_json::Value;

use crate::tools::*;

pub const FEEDS: [&str; 7] = [
    "node",
    "php",
    "rust",
    "nginx",
    "tailscale",
    "mysql",
    "aurora-mysql",
];
pub const RANKS: [&str; 4] = ["critical", "high", "medium", "low"];

/// A name such as hoytech/strfry has a feed too: the advisories that GitHub repository publishes.
pub fn has_feed(name: &str) -> bool {
    FEEDS.contains(&name) || name.contains('/')
}

/// Whether one release closes many holes at once, which then read as one finding, as a package's do.
pub fn in_bulk(rt: &str) -> bool {
    matches!(rt, "mysql" | "aurora-mysql")
}

/// Affected from the first version on and below the second, the fixed one, or up to the third.
#[derive(Serialize, Deserialize, Clone, PartialEq)]
pub struct Span(pub Vec<u64>, pub Option<Vec<u64>>, pub Option<Vec<u64>>);

#[derive(Serialize, Deserialize, Clone)]
pub struct Advisory {
    pub id: String,
    pub epoch: i64,
    pub rank: String,
    pub text: String,
    pub url: String,
    pub ranges: Vec<Span>,
}

/// How many numbers of a version name a release line that gets fixes of its own.
fn line_length(rt: &str) -> usize {
    if matches!(rt, "node" | "rust" | "tailscale") {
        1
    } else {
        2
    }
}

pub fn feed(rt: &str) -> Res<Vec<Advisory>> {
    match rt {
        "node" => node(),
        "php" => github("php/php-src", 2),
        "rust" => github("rust-lang/rust", 1),
        "nginx" => nginx(),
        "tailscale" => tailscale(),
        "mysql" => mysql(),
        "aurora-mysql" => aurora(),
        repo => github(repo, 1),
    }
}

fn head(version: &[u64], n: usize) -> &[u64] {
    &version[..n.min(version.len())]
}

/// Ranges for fixed releases that name no first affected one, such as Node's. A release made for
/// several lines at once also covers every older line, which gets no fix any more.
fn release_lines<'a>(fixed: impl IntoIterator<Item = &'a String>, n: usize) -> Vec<Span> {
    let mut fixed: Vec<_> = fixed.into_iter().map(|f| numbers(f)).collect();
    fixed.sort();
    let several = fixed.len() > 1;
    let from = |f: &[u64]| {
        if several {
            vec![0]
        } else {
            head(f, n).to_vec()
        }
    };
    fixed
        .into_iter()
        .map(|f| Span(from(&f), Some(f), None))
        .collect()
}

fn sorted_versions(versions: impl IntoIterator<Item = String>) -> Vec<String> {
    let mut v: Vec<_> = versions
        .into_iter()
        .collect::<BTreeSet<_>>()
        .into_iter()
        .collect();
    v.sort_by_key(|v| numbers(v));
    v
}

/// The text of an element in a post of an RSS feed.
fn element(post: &str, name: &str) -> Res<String> {
    let (open, close) = (format!("<{name}>"), format!("</{name}>"));
    let rest = post
        .split_once(&open)
        .and_then(|(_, rest)| rest.split_once(&close));
    let value = rest
        .ok_or_else(|| format!("a post has no {name}"))?
        .0
        .trim();
    Ok(value
        .trim_start_matches("<![CDATA[")
        .trim_end_matches("]]>")
        .to_string())
}

/// When each entry of a page that gives no dates was first seen: 0 for those of the first fetch.
struct Seen {
    file: &'static str,
    at: BTreeMap<String, i64>,
    first: bool,
}

impl Seen {
    fn load(file: &'static str) -> Seen {
        let at: BTreeMap<String, i64> = read(file)
            .lines()
            .filter_map(|l| l.split_once('\t'))
            .map(|(id, at)| (id.into(), at.parse().unwrap_or(0)))
            .collect();
        let first = at.is_empty();
        Seen { file, at, first }
    }

    fn epoch(&mut self, id: &str) -> i64 {
        let new = if self.first { 0 } else { *NOW };
        *self.at.entry(id.into()).or_insert(new)
    }

    fn save(&self) -> Res<()> {
        let lines = self.at.iter().map(|(id, at)| format!("{id}\t{at}\n"));
        write(self.file, &lines.collect::<String>())
    }
}

fn node() -> Res<Vec<Advisory>> {
    let xml = curl("https://nodejs.org/en/feed/vulnerability.xml", &[], 20)?;
    let xml = String::from_utf8_lossy(&xml);
    let mut posts: BTreeMap<String, Vec<String>> = load("node-posts.json");
    let mut items = vec![];
    for block in re!(r"(?s)<item>(.*?)</item>").captures_iter(&xml) {
        let field = |name: &str| element(&block[1], name);
        let at = DateTime::parse_from_rfc2822(&field("pubDate")?)?.timestamp();
        items.push((field("link")?, at, field("title")?));
    }
    if items.is_empty() {
        return Err("the Node feed holds no posts".into());
    }
    // A post announces the release days before it names the fixed versions.
    let due: Vec<&String> = items
        .iter()
        .filter(|(link, epoch, _)| !posts.contains_key(link) || *epoch > *NOW - 2 * WEEK)
        .map(|(link, ..)| link)
        .collect();
    let raw = "https://raw.githubusercontent.com/nodejs/nodejs.org/main/apps/site/pages/en/blog/vulnerability";
    let urls: Vec<_> = due
        .iter()
        .map(|l| format!("{raw}/{}.md", l.rsplit('/').next().unwrap_or_default()))
        .collect();
    for (link, body) in due.into_iter().zip(curl_all(&urls)?) {
        let Some(body) = body else { continue };
        let post = String::from_utf8_lossy(&body);
        let all =
            |re: &regex::Regex| sorted_versions(re.captures_iter(&post).map(|c| c[1].to_string()));
        let mut fixed = all(re!(
            r"(?m)^\s*[-*]\s+(?:\*\*)?\[?Node\.?js\s+v?([0-9]+\.[0-9]+\.[0-9]+)(?:[^0-9.\-]|$)"
        ));
        if fixed.is_empty() {
            fixed = all(re!(
                r"(?m)blog/release/v([0-9]+\.[0-9]+\.[0-9]+)(?:[^0-9.\-]|$)"
            ));
        }
        posts.insert(link.clone(), fixed);
    }
    write("node-posts.json", &serde_json::to_string(&posts)?)?;
    let advisory = |(link, epoch, title): (String, i64, String)| {
        let mut fixed = posts.get(&link).cloned().unwrap_or_default();
        if fixed.is_empty() {
            let named = re!(r"Node\.js ([0-9]+\.[0-9]+\.[0-9]+) fixes").captures_iter(&title);
            fixed = named.map(|c| c[1].to_string()).collect();
        }
        let more = match fixed.iter().all(|v| title.contains(v)) {
            true => String::new(),
            false => format!(", fixed in {}", fixed.join(", ")),
        };
        let text = one_line(&(title + &more));
        Advisory {
            id: link.clone(),
            epoch,
            rank: "-".into(),
            text,
            url: link,
            ranges: release_lines(&fixed, 1),
        }
    };
    Ok(items.into_iter().map(advisory).collect())
}

fn github(repo: &str, n: usize) -> Res<Vec<Advisory>> {
    let address =
        format!("repos/{repo}/security-advisories?per_page=100&sort=published&direction=desc");
    let signed_in = Command::new("gh")
        .args(["api", &address])
        .output()
        .ok()
        .filter(|r| r.status.success());
    let body = match signed_in {
        Some(r) => r.stdout,
        None => curl(
            &format!("https://api.github.com/{address}"),
            &["-H", "Accept: application/vnd.github+json"],
            30,
        )?,
    };
    let mut out = vec![];
    for a in serde_json::from_slice::<Vec<Value>>(&body)? {
        let field = |key: &str| {
            a[key]
                .as_str()
                .ok_or_else(|| format!("an advisory has no {key}"))
        };
        let Ok(published) = field("published_at") else {
            continue;
        };
        if !a["withdrawn_at"].is_null() {
            continue;
        }
        let (mut ranges, mut patched) = (vec![], vec![]);
        for v in a["vulnerabilities"].as_array().into_iter().flatten() {
            let (mut low, mut fixed, mut last) = (vec![0], None, None);
            let range = v["vulnerable_version_range"].as_str().unwrap_or_default();
            for c in re!(r"(>=|<=|<|=)\s*([0-9]+(?:\.[0-9]+)*)").captures_iter(range) {
                match &c[1] {
                    ">=" => low = numbers(&c[2]),
                    "<" => fixed = Some(numbers(&c[2])),
                    _ => last = Some(numbers(&c[2])),
                }
            }
            let patches = v["patched_versions"].as_str().unwrap_or_default();
            let patches: Vec<_> = re!(r"[0-9]+\.[0-9]+\.[0-9]+")
                .find_iter(patches)
                .map(|m| m.as_str().to_string())
                .collect();
            if let (Some(l), [patch]) = (&last, &patches[..])
                && numbers(patch) > *l
            {
                (fixed, last) = (Some(numbers(patch)), None);
            }
            patched.extend(patches);
            let span = Span(low, fixed, last);
            if (span.1.is_some() || span.2.is_some()) && !ranges.contains(&span) {
                ranges.push(span);
            }
        }
        let patched = sorted_versions(patched);
        let id = field("ghsa_id")?;
        let mut text = format!(
            "{} {}",
            a["cve_id"].as_str().unwrap_or(id),
            field("summary")?
        );
        if !patched.is_empty() {
            text += &format!(", patched in {}", patched.join(", "));
        }
        if ranges.is_empty() {
            ranges = release_lines(&patched, n);
        }
        out.push(Advisory {
            id: id.into(),
            epoch: DateTime::parse_from_rfc3339(published)?.timestamp(),
            rank: a["severity"].as_str().unwrap_or("-").into(),
            text: one_line(&text),
            url: field("html_url")?.into(),
            ranges,
        });
    }
    Ok(out)
}

fn nginx() -> Res<Vec<Advisory>> {
    let page = "https://nginx.org/en/security_advisories.html";
    let html = curl(page, &[], 20)?;
    let html = String::from_utf8_lossy(&html);
    let mut seen = Seen::load("nginx-seen");
    let version = re!(r"[0-9]+\.[0-9]+\.[0-9]+");
    let mut out = vec![];
    let entries: Vec<_> = re!(r"(?s)<li><p>(.*?)</p></li>")
        .captures_iter(&html)
        .collect();
    if entries.is_empty() {
        return Err("the nginx page holds no advisories".into());
    }
    for entry in entries {
        let entry = &entry[1];
        let title = re!(r"<[^>]+>")
            .replace_all(entry.split("<br>").next().unwrap_or_default(), "")
            .into_owned();
        let id = re!(r"CVE-[0-9]+-[0-9]+")
            .find(entry)
            .map_or(title.clone(), |m| m.as_str().into());
        let safe = re!(r"Not vulnerable: ([^<]*)").captures(entry);
        let hit = re!(r"<br>\s*Vulnerable: ([^<]*)").captures(entry);
        let (Some(safe), Some(hit)) = (safe, hit) else {
            continue;
        };
        if hit[1].contains("Windows") || numbers(&safe[1]).is_empty() {
            continue;
        }
        let epoch = seen.epoch(&id);
        let mut ranges = vec![];
        for span in hit[1].split(',') {
            let Some(from) = version.find(span).map(|m| numbers(m.as_str())) else {
                continue;
            };
            let fixes = version
                .find_iter(&safe[1])
                .map(|m| numbers(m.as_str()))
                .filter(|f| *f > from);
            ranges.extend(fixes.map(|f| Span(from.clone(), Some(f), None)));
        }
        let rank = re!(r"Severity: (\w+)")
            .captures(entry)
            .map(|c| c[1].to_lowercase());
        out.push(Advisory {
            text: one_line(&format!(
                "{id} {title}, vulnerable {}, not vulnerable {}",
                &hit[1], &safe[1]
            )),
            id,
            epoch,
            rank: rank
                .filter(|r| RANKS.contains(&r.as_str()))
                .unwrap_or("-".into()),
            url: page.into(),
            ranges,
        });
    }
    seen.save()?;
    Ok(out)
}

fn tailscale() -> Res<Vec<Advisory>> {
    let xml = curl(
        "https://tailscale.com/security-bulletins/index.xml",
        &[],
        20,
    )?;
    let xml = String::from_utf8_lossy(&xml);
    let mut out = vec![];
    for post in re!(r"(?s)<item>(.*?)</item>").captures_iter(&xml) {
        let field = |name: &str| element(&post[1], name);
        let (id, says) = (field("title")?, plain(&entities(&field("description")?)));
        let fixed: Vec<_> = tailscale_fix(&says).into_iter().collect();
        let what = says
            .trim_start_matches("Description")
            .trim_start_matches([' ', ':']);
        let what = what.split(" What happened?").next().unwrap_or_default();
        let what: String = what.chars().take(200).collect();
        let fix = match fixed.first() {
            Some(v) => format!(", fixed in {v}"),
            None => String::new(),
        };
        out.push(Advisory {
            text: one_line(&format!("{id} {}{fix}", what.trim_end_matches('.'))),
            id,
            epoch: DateTime::parse_from_rfc2822(&field("pubDate")?)?.timestamp(),
            rank: "-".into(),
            url: field("link")?,
            ranges: release_lines(&fixed, 1),
        });
    }
    if out.is_empty() {
        return Err("the Tailscale feed holds no bulletins".into());
    }
    Ok(out)
}

/// The fixed version a bulletin names. Many name none: the fault was in Tailscale's own service.
fn tailscale_fix(says: &str) -> Option<String> {
    let named = re!(concat!(
        r"(?i)\b(?:(?:fixed (?:this \w+ )?in|(?:upgrade|update)\b[^.]{0,60}? to)",
        r" (?:(?:tailscale|client) )?(?:version )?v?([0-9]+\.[0-9]+(?:\.[0-9]+)?)",
        r"|version ([0-9]+\.[0-9]+(?:\.[0-9]+)?) (?:fixes|resolves|redacts)",
        r"|tailscale v([0-9]+\.[0-9]+(?:\.[0-9]+)?) or later)"
    ))
    .captures(says)?;
    let version = named.iter().skip(1).flatten().next()?;
    Some(version.as_str().into())
}

/// A hole in MySQL Server, from the tables of Oracle's monthly security pages.
#[derive(Serialize, Deserialize, Clone)]
struct Oracle {
    cve: String,
    part: String,
    score: String,
    no_login: bool,
    /// Such as "8.4.0-8.4.12, 9.7.0-9.7.3", or "8.0.40 and prior" until 2025.
    affected: String,
    epoch: i64,
    url: String,
}

impl Oracle {
    fn rank(&self) -> &'static str {
        match self.score.parse::<f64>().unwrap_or(0.0) {
            s if s >= 9.0 => "critical",
            s if s >= 7.0 => "high",
            s if s >= 4.0 => "medium",
            s if s > 0.0 => "low",
            _ => "-",
        }
    }

    fn says(&self) -> String {
        let login = if self.no_login {
            ", open over the network without a login"
        } else {
            ""
        };
        format!("{}, score {}{login}", self.part, self.score)
    }
}

const ORACLE: &str = "https://www.oracle.com/security-alerts/";

/// Oracle's pages by name, each with the revision it was read at and its holes.
type Pages = BTreeMap<String, (String, Vec<Oracle>)>;

/// Reads each of Oracle's pages that is new or was revised since the last fetch.
fn read_oracle() -> Res<()> {
    let index = curl(ORACLE, &[], 30)?;
    let index = String::from_utf8_lossy(&index);
    let mut pages: Pages = load("oracle.json");
    let listed: Vec<_> = re!(
        r#"(?s)/security-alerts/(cs?pu[a-z]{3}20[0-9]{2})\.html"[^>]*>[^<]*</a></td>\s*<td>(.*?)</td>"#
    )
    .captures_iter(&index)
    .map(|c| (c[1].to_string(), plain(&c[2])))
    .collect();
    if listed.is_empty() {
        return Err("Oracle's index names no security page".into());
    }
    let due: Vec<_> = listed
        .into_iter()
        .filter(|(name, revision)| pages.get(name).is_none_or(|p| p.0 != *revision))
        .collect();
    let urls: Vec<_> = due
        .iter()
        .map(|(name, _)| format!("{ORACLE}{name}.html"))
        .collect();
    let mut failed = vec![];
    for ((name, revision), body) in due.into_iter().zip(curl_all(&urls)?) {
        let holes = body.ok_or_else(|| "no answer".into());
        match holes.and_then(|b| oracle_page(&name, &String::from_utf8_lossy(&b))) {
            Ok(holes) => drop(pages.insert(name, (revision, holes))),
            Err(e) => failed.push(format!("{name}: {e}")),
        }
    }
    write("oracle.json", &serde_json::to_string(&pages)?)?;
    match failed.is_empty() {
        true => Ok(()),
        false => Err(failed.join(", ").into()),
    }
}

fn oracle_page(name: &str, html: &str) -> Res<Vec<Oracle>> {
    let released = re!(r"<td>([0-9]{4}-[A-Za-z]+-[0-9]{1,2})</td>\s*<td>\s*Rev 1\b")
        .captures(html)
        .ok_or("the page gives no release date")?;
    let released = NaiveDate::parse_from_str(&released[1], "%Y-%B-%d")?;
    let epoch = released.and_time(NaiveTime::MIN).and_utc().timestamp();
    let (mut out, mut rows) = (vec![], 0);
    for row in re!(r"(?s)<tr[^>]*>(.*?)</tr>").captures_iter(html) {
        let cells: Vec<_> = re!(r"(?s)<t[hd][^>]*>(.*?)</t[hd]>")
            .captures_iter(&row[1])
            .map(|c| plain(&c[1]))
            .collect();
        // The cells: CVE, product, component, protocol, whether no login is needed, score, the
        // eight parts of the score, versions, notes.
        let [cve, product, part, _, no_login, score, .., affected, _] = &cells[..] else {
            continue;
        };
        if cells.len() != 16 || !cve.starts_with("CVE-") {
            continue;
        }
        rows += 1;
        if !product.contains("MySQL Server") {
            continue;
        }
        let own = affected
            .split(';')
            .find_map(|a| a.trim().strip_prefix("MySQL Server:"));
        out.push(Oracle {
            cve: cve.clone(),
            part: part.clone(),
            score: score.clone(),
            no_login: no_login == "Yes",
            affected: own.unwrap_or(affected).trim().into(),
            epoch,
            url: format!("{ORACLE}{name}.html"),
        });
    }
    if rows == 0 {
        return Err("the page holds no table of holes".into());
    }
    Ok(out)
}

fn oracle_holes() -> impl Iterator<Item = Oracle> {
    let pages: Pages = load("oracle.json");
    pages.into_values().flat_map(|(_, holes)| holes)
}

fn mysql() -> Res<Vec<Advisory>> {
    read_oracle()?;
    Ok(oracle_holes()
        .map(|h| Advisory {
            // One CVE can be in two pages, for two parts of MySQL fixed in different releases.
            id: format!("{} {}", h.cve, day(h.epoch)),
            epoch: h.epoch,
            rank: h.rank().into(),
            text: format!("{} {}, in {}", h.cve, h.says(), h.affected),
            ranges: oracle_ranges(&h.affected),
            url: h.url,
        })
        .collect())
}

/// Oracle names the last affected version of each line, never the fixed one.
fn oracle_ranges(affected: &str) -> Vec<Span> {
    let mut out = vec![];
    for part in affected.split(',') {
        let versions: Vec<_> = re!(r"[0-9]+(?:\.[0-9]+)+")
            .find_iter(part)
            .map(|m| numbers(m.as_str()))
            .collect();
        let (low, last) = match &versions[..] {
            [from, to] => (from.clone(), to),
            // "8.4.3 and prior" leaves 8.0 out, which has its own entry when it is affected.
            [to] if part.contains("prior") => match to[..2] {
                [8, minor] if minor > 0 => (vec![8, 1], to),
                [9, _] => (vec![9], to),
                _ => (head(to, 2).to_vec(), to),
            },
            [only] => (only.clone(), only),
            _ => continue,
        };
        out.push(Span(low, None, Some(last.clone())));
    }
    out
}

/// Amazon lists the releases of Aurora that fix a hole, and Oracle's tables what the hole is.
fn aurora() -> Res<Vec<Advisory>> {
    let page = "https://docs.aws.amazon.com/AmazonRDS/latest/AuroraMySQLReleaseNotes/AuroraMySQL.CVE_list.html";
    let html = curl(page, &[], 30)?;
    let html = String::from_utf8_lossy(&html);
    if let Err(e) = read_oracle() {
        eprintln!("Oracle's scores: {e}");
    }
    let known: HashMap<_, _> = oracle_holes().map(|h| (h.cve.clone(), h)).collect();
    let mut seen = Seen::load("aurora-mysql-seen");
    let mut out = vec![];
    for entry in re!(r"(?s)<li(?:\s[^>]*)?>(.*?)</li>").captures_iter(&html) {
        let entry = plain(&entry[1]);
        let Some(c) = re!(r"^(CVE-[0-9]+-[0-9]+)\s*:\s*([0-9., ]+)$").captures(&entry) else {
            continue;
        };
        let hole = known.get(&c[1]);
        let says = hole.map_or(String::new(), |h| format!(" {}", h.says()));
        let fixed = c[2].split(',').map(numbers).filter(|f| !f.is_empty());
        out.push(Advisory {
            id: c[1].into(),
            epoch: seen.epoch(&c[1]),
            rank: hole.map_or("-", Oracle::rank).into(),
            text: format!(
                "{}{says}, fixed in Aurora {}",
                &c[1],
                c[2].trim().replace(" ,", ",")
            ),
            url: page.into(),
            ranges: fixed
                .map(|f| Span(head(&f, 1).to_vec(), Some(f), None))
                .collect(),
        });
    }
    if out.is_empty() {
        return Err("Amazon's list holds no holes".into());
    }
    seen.save()?;
    Ok(out)
}

#[derive(Serialize, Deserialize, Clone, Copy, PartialEq, Debug)]
#[serde(rename_all = "lowercase")]
pub enum Status {
    Yes,
    Maybe,
    Unknown,
}

/// When each release line last got a fix.
pub type LastFixes = HashMap<Vec<u64>, i64>;

pub fn last_fixes(rt: &str, advisories: &[Advisory]) -> LastFixes {
    let mut last = HashMap::new();
    for a in advisories {
        for fixed in a.ranges.iter().filter_map(|r| r.1.as_ref()) {
            let at = last
                .entry(head(fixed, line_length(rt)).to_vec())
                .or_insert(0);
            *at = a.epoch.max(*at);
        }
    }
    last
}

/// The version at the start of a tag, such as 24 in 24-alpine. Amazon writes Aurora's as
/// 8.0.mysql_aurora.3.12.0, and the last part names the release.
fn stated(version: &str) -> Vec<u64> {
    let version = version.rsplit("mysql_aurora.").next().unwrap_or_default();
    re!(r"^[v^~]?([0-9]+(?:\.[0-9]+){0,3})(?:[^0-9.]|$)")
        .captures(version)
        .map_or(vec![], |c| numbers(&c[1]))
}

/// The first release that closes the hole for a version, or the last open one, which is all that
/// Oracle names.
pub fn closes(rt: &str, version: &str, a: &Advisory) -> Option<String> {
    let given = stated(version);
    if rt == "mysql" {
        let last = a.ranges.iter().filter_map(|r| Some((&r.0, r.2.as_ref()?)));
        let around = |(low, last): &(&Vec<u64>, &Vec<u64>)| {
            **low <= given && *head(&given, last.len()) <= last[..]
                || head(last, given.len()) == given
        };
        return last.filter(around).map(|(_, l)| dotted(l)).next_back();
    }
    let after = a.ranges.iter().filter_map(|r| r.1.as_ref());
    let after = after.filter(|f| **f > given && head(f, 1) >= head(&given, 1));
    let n = line_length(rt);
    let next = after.min_by_key(|f| (head(f, n) != head(&given, n), *f))?;
    // Amazon writes the minor number of these with two digits, as in 3.04.5.
    Some(match &next[..] {
        [major @ ..=3, minor, rest] => format!("{major}.{minor:02}.{rest}"),
        _ => dotted(next),
    })
}

/// Whether Oracle's pages of the last half year name the release line of a MySQL version. They
/// leave out a line that Oracle no longer supports, whatever holes it has.
pub fn still_named(version: &str, advisories: &[Advisory]) -> bool {
    let given = stated(version);
    let around = |Span(low, _, last): &Span| {
        last.as_ref()
            .is_some_and(|l| head(low, 2) <= head(&given, 2) && head(&given, 2) <= head(l, 2))
    };
    let recent = advisories.iter().filter(|a| a.epoch > *NOW - 183 * DAY);
    given.len() < 2 || recent.flat_map(|a| &a.ranges).any(around)
}

/// Whether an advisory touches a version, and what to add about it; None when the version is safe.
///
/// A tag such as 24-alpine names a line and not a version, so the image may hold any release of it.
pub fn compare(
    rt: &str,
    version: &str,
    a: &Advisory,
    last: &LastFixes,
) -> Option<(Status, String)> {
    if a.ranges.is_empty() {
        return Some((
            Status::Unknown,
            "the advisory names no fixed version".into(),
        ));
    }
    let n = line_length(rt);
    let mut given = stated(version);
    let line = head(&given, n).to_vec();
    if given.len() < 3 {
        let odd = u64::from(!version.starts_with("stable"));
        let built = |f: &&Vec<u64>| {
            head(f, given.len()) == given && (rt != "nginx" || !given.is_empty() || f[1] % 2 == odd)
        };
        let last = |r: &'_ Span| r.2.clone().filter(|_| rt == "mysql");
        if a.ranges
            .iter()
            .filter_map(|r| r.1.clone().or(last(r)))
            .any(|f| built(&&f))
        {
            let since = match in_bulk(rt) {
                true => "the fix".into(),
                false => day(a.epoch),
            };
            return Some((
                Status::Maybe,
                format!("unless it was built again since {since}"),
            ));
        }
        given.resize(3, 1_000_000);
    }
    let in_line = |n: usize, longer: usize| -> Vec<_> {
        let same = |f: &Vec<u64>| f.len() > longer && head(f, n) == head(&given, n);
        let spans = a.ranges.iter();
        spans.filter(|r| r.1.as_ref().is_some_and(same)).collect()
    };
    // A release with a fourth number, such as 8.4.7.1, is the fix for 8.4.7 alone.
    let own = Some(in_line(3, 3)).filter(|own| !own.is_empty());
    let own = own.unwrap_or_else(|| in_line(n, 0));
    let hit = |Span(low, fixed, upto): &Span| {
        let below = fixed
            .as_ref()
            .map(|f| given < *f)
            .or(upto.as_ref().map(|u| *head(&given, u.len()) <= u[..]));
        *low <= given && below == Some(true)
    };
    if !own.is_empty() || rt == "rust" || in_bulk(rt) {
        let hit = if own.is_empty() {
            a.ranges.iter().any(hit)
        } else {
            own.into_iter().any(hit)
        };
        return hit.then_some((Status::Yes, String::new()));
    }
    if !a.ranges.iter().any(hit) {
        return None;
    }
    let says = format!("the advisory names no fix for the {} line", dotted(&line));
    // A line that had a fix this recently still gets them, so an advisory that names none may not concern it.
    let recent =
        |(l, at): (&Vec<u64>, &i64)| head(l, line.len()) == line && *at >= a.epoch - 90 * DAY;
    Some(match rt != "nginx" && last.iter().any(recent) {
        true => (Status::Unknown, says + ", which still gets fixes"),
        false => (Status::Yes, says),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn advisory(ranges: &[(&str, &str)]) -> Advisory {
        let ranges = ranges
            .iter()
            .map(|(low, fixed)| Span(numbers(low), Some(numbers(fixed)), None))
            .collect();
        Advisory {
            id: "x".into(),
            epoch: *NOW,
            rank: "-".into(),
            text: String::new(),
            url: String::new(),
            ranges,
        }
    }

    fn status(rt: &str, version: &str, a: &Advisory) -> Option<Status> {
        compare(rt, version, a, &last_fixes(rt, std::slice::from_ref(a))).map(|(s, _)| s)
    }

    #[test]
    fn compares_within_the_release_line() {
        let a = advisory(&[("0", "22.23.5"), ("0", "24.24.0")]);
        assert_eq!(status("node", "24.23.0", &a), Some(Status::Yes));
        assert_eq!(status("node", "v24.24.0", &a), None);
        assert_eq!(status("node", "22.23.5-alpine", &a), None);
        assert_eq!(status("node", "18.20.8", &a), Some(Status::Yes));
        assert_eq!(status("node", "25.1.0", &a), None);
    }

    #[test]
    fn a_tag_that_names_a_line_may_be_affected() {
        let a = advisory(&[("8.3.0", "8.3.38"), ("8.4.0", "8.4.20")]);
        assert_eq!(status("php", "8.3-fpm-alpine", &a), Some(Status::Maybe));
        assert_eq!(status("php", "8", &a), Some(Status::Maybe));
        assert_eq!(status("php", "latest", &a), Some(Status::Maybe));
        assert_eq!(status("php", "8.2-fpm", &a), None);
    }

    #[test]
    fn a_line_with_recent_fixes_and_none_named_is_not_compared() {
        let mut a = advisory(&[("8.4.0", "8.4.20")]);
        a.ranges
            .push(Span(numbers("8.2.0"), None, Some(numbers("8.2.99"))));
        assert_eq!(status("php", "8.2.1", &a), Some(Status::Yes));
        let fixed = HashMap::from([(vec![8, 2], *NOW)]);
        assert_eq!(
            compare("php", "8.2.1", &a, &fixed).map(|(s, _)| s),
            Some(Status::Unknown)
        );
    }

    fn oracle(affected: &str) -> Advisory {
        Advisory {
            ranges: oracle_ranges(affected),
            ..advisory(&[])
        }
    }

    #[test]
    fn mysql_is_open_up_to_the_last_version_oracle_names() {
        let a = oracle("8.4.0-8.4.13, 9.7.0-9.7.4, 26.10");
        assert_eq!(status("mysql", "8.4.13", &a), Some(Status::Yes));
        assert_eq!(status("mysql", "8.4.14", &a), None);
        assert_eq!(status("mysql", "8.0.33", &a), None);
        assert_eq!(status("mysql", "26.10.1", &a), Some(Status::Yes));
        assert_eq!(status("mysql", "8.4", &a), Some(Status::Maybe));
        assert_eq!(status("mysql", "", &a), Some(Status::Maybe));
        assert_eq!(status("mysql", "8.0", &a), None);
        assert_eq!(closes("mysql", "8.4.2", &a).as_deref(), Some("8.4.13"));
        assert_eq!(closes("mysql", "8.4", &a).as_deref(), Some("8.4.13"));
    }

    #[test]
    fn and_prior_stays_in_its_release_line() {
        let a = oracle("8.4.3 and prior, 9.1.0 and prior");
        assert_eq!(status("mysql", "8.0.33", &a), None);
        assert_eq!(status("mysql", "8.3.0", &a), Some(Status::Yes));
        assert_eq!(status("mysql", "9.0.1", &a), Some(Status::Yes));
        let a = oracle("5.7.43 and prior, 8.0.34 and prior, 8.1.0");
        assert_eq!(status("mysql", "8.0.33", &a), Some(Status::Yes));
        assert_eq!(status("mysql", "5.6.51", &a), None);
        assert_eq!(closes("mysql", "8.0.33", &a).as_deref(), Some("8.0.34"));
    }

    #[test]
    fn oracle_pages_give_the_holes_of_mysql_server() {
        let row = |product: &str, affected: &str| {
            let score = "<td>x</td>".repeat(8);
            format!(
                "<tr><th>CVE-2026-1</th><td>{product}</td><td>Server: DDL</td><td>MySQL</td>\
                 <td>No</td><td>6.5</td>{score}<td>{affected}</td><td>&nbsp;</td></tr>"
            )
        };
        let page = format!(
            "<td>2026-October-20</td> <td>Rev 1. Initial Release</td><table>{}{}</table>",
            row("MySQL Workbench", "8.0.0-8.0.47"),
            row(
                "MySQL Server, MySQL Cluster",
                "MySQL Server: 8.4.0-8.4.12;<br> MySQL Cluster: 8.0.0-8.0.47"
            ),
        );
        let holes = oracle_page("cpuoct2026", &page).unwrap();
        assert_eq!(holes.len(), 1);
        assert_eq!(holes[0].affected, "8.4.0-8.4.12");
        assert_eq!(holes[0].rank(), "medium");
        assert_eq!(day(holes[0].epoch), "2026-10-20");
        assert!(oracle_page("cpuoct2026", "<td>2026-October-20</td><td>Rev 1</td>").is_err());
    }

    #[test]
    fn aurora_is_fixed_in_its_own_line_or_the_next_release() {
        let a = advisory(&[
            ("8", "8.4.8"),
            ("8", "8.4.7.1"),
            ("3", "3.14.0"),
            ("3", "3.10.6"),
        ]);
        let open = [
            ("3.12.0", "3.14.0"),
            ("8.0.mysql_aurora.3.10.5", "3.10.6"),
            ("3.04.2", "3.10.6"),
            ("8.4.7", "8.4.7.1"),
            ("8.4.6", "8.4.7.1"),
        ];
        for (version, fix) in open {
            assert_eq!(status("aurora-mysql", version, &a), Some(Status::Yes));
            assert_eq!(closes("aurora-mysql", version, &a).as_deref(), Some(fix));
        }
        for version in ["3.14.0", "3.10.6", "3.10.7", "8.4.7.1", "8.4.8"] {
            assert_eq!(status("aurora-mysql", version, &a), None, "{version}");
        }
        let a = advisory(&[("3", "3.04.4")]);
        assert_eq!(
            closes("aurora-mysql", "3.04.2", &a).as_deref(),
            Some("3.04.4")
        );
    }

    #[test]
    fn tailscale_bulletins_word_the_fix_in_many_ways() {
        let named = [
            (
                "The issue is fixed in Tailscale version 1.106.3 or newer.",
                "1.106.3",
            ),
            ("This was fixed in version 1.90.8.", "1.90.8"),
            (
                "Update any Tailscale clients to version 1.78.0 or later.",
                "1.78.0",
            ),
            ("We fixed this bug in client version 1.68.0.", "1.68.0"),
            ("Tailscale version 1.66.0 fixes the issue.", "1.66.0"),
            ("Version 1.48.1 resolves it.", "1.48.1"),
            ("Tailscale v1.104.2 or later includes Go 1.27.3", "1.104.2"),
            (
                "On Windows 10 and later, upgrade to Tailscale 1.52 (released",
                "1.52",
            ),
        ];
        for (says, version) in named {
            assert_eq!(tailscale_fix(says).as_deref(), Some(version), "{says}");
        }
        assert_eq!(
            tailscale_fix("Upgrade to libtailscale version 0.2.0."),
            None
        );
        assert_eq!(
            tailscale_fix("We fixed the control plane on 2 March."),
            None
        );
    }

    #[test]
    fn nginx_latest_is_the_odd_line() {
        let a = advisory(&[("1.28.0", "1.30.9")]);
        assert_eq!(status("nginx", "stable-alpine", &a), Some(Status::Maybe));
        assert_eq!(status("nginx", "latest", &a), None);
        assert_eq!(status("nginx", "1.28.0", &a), Some(Status::Yes));
    }
}
