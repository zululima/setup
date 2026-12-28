//! The advisories of what runs beside the packages, and which of them touch a version.

use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::process::Command;

use chrono::{DateTime, NaiveDate, NaiveTime};
use serde::{Deserialize, Serialize};
use serde_json::Value;

use crate::tools::*;

pub const FEEDS: [&str; 9] = [
    "node",
    "php",
    "rust",
    "nginx",
    "tailscale",
    "mysql",
    "aurora-mysql",
    "rustdesk",
    "syncthing",
];
pub const RANKS: [&str; 4] = ["critical", "high", "medium", "low"];

/// A name such as owner/repo has a feed too: the advisories that GitHub repository publishes, or with
/// #package after it, those that name that package.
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
    /// Whether it names versions that have the hole and nothing that closes it.
    #[serde(default)]
    pub unfixed: bool,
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
        name if recorded(name).is_some() => nvd(name),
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
    for block in re!(r"(?s)<item(?:\s[^>]*)?>(.*?)</item>").captures_iter(&xml) {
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
            unfixed: false,
        }
    };
    Ok(items.into_iter().map(advisory).collect())
}

fn github(name: &str, n: usize) -> Res<Vec<Advisory>> {
    let (repo, package) = match name.split_once('#') {
        Some((repo, package)) => (repo, Some(package)),
        None => (name, None),
    };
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
        let named = |v: &&Value| {
            let its = v["package"]["name"].as_str().unwrap_or_default();
            package.is_none_or(|p| its.eq_ignore_ascii_case(p))
        };
        let holes: Vec<_> = a["vulnerabilities"]
            .as_array()
            .into_iter()
            .flatten()
            .filter(named)
            .collect();
        if package.is_some() && holes.is_empty() {
            continue;
        }
        let (mut ranges, mut patched) = (vec![], vec![]);
        for v in holes {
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
            unfixed: false,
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
            unfixed: false,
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
    for post in re!(r"(?s)<item(?:\s[^>]*)?>(.*?)</item>").captures_iter(&xml) {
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
            unfixed: false,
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

fn severity(score: f64) -> &'static str {
    match score {
        s if s >= 9.0 => "critical",
        s if s >= 7.0 => "high",
        s if s >= 4.0 => "medium",
        s if s > 0.0 => "low",
        _ => "-",
    }
}

impl Oracle {
    fn rank(&self) -> &'static str {
        severity(self.score.parse().unwrap_or(0.0))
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
            unfixed: false,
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
            unfixed: false,
        });
    }
    if out.is_empty() {
        return Err("Amazon's list holds no holes".into());
    }
    seen.save()?;
    Ok(out)
}

/// A program whose holes only the public CVE records name: the products that are the program there,
/// and how a record opens that is about another program of the same project.
fn recorded(name: &str) -> Option<(&'static [&'static str], Option<&'static regex::Regex>)> {
    Some(match name {
        // One company that reports holes to the list calls it the client for Windows.
        "rustdesk" => (&["rustdesk", "rustdesk client", "client for windows"], None),
        "syncthing" => (
            &["syncthing"],
            Some(re!(
                r"(?i)^(?:syncthing )?(?:st\w+srv\b|(?:relay|discovery)[a-z ]* server\b)"
            )),
        ),
        _ => return None,
    })
}

/// The CVE records that name a program, from the National Vulnerability Database. Its answer holds
/// all of them each time, so it is asked every two hours.
fn nvd(name: &str) -> Res<Vec<Advisory>> {
    let file = format!("nvd-{name}.json");
    if modified(&STATE.join(&file)).is_none_or(|at| *NOW - at >= 2 * 3600) {
        let url = format!(
            "https://services.nvd.nist.gov/rest/json/cves/2.0?keywordSearch={name}&resultsPerPage=2000"
        );
        let body = String::from_utf8(curl(&url, &[], 60)?)?;
        records(name, &body)?;
        write(&file, &body)?;
    }
    records(name, &read(&file))
}

fn records(name: &str, body: &str) -> Res<Vec<Advisory>> {
    let (products, other) = recorded(name).ok_or("no record is known to name it")?;
    let doc: Value = serde_json::from_str(body)?;
    let all = doc["vulnerabilities"].as_array().filter(|v| !v.is_empty());
    let mut out = vec![];
    for cve in all.ok_or("the answer holds no records")? {
        let cve = &cve["cve"];
        let field = |key: &str| {
            cve[key]
                .as_str()
                .ok_or_else(|| format!("a record has no {key}"))
        };
        let id = field("id")?;
        let says = cve["descriptions"].as_array().into_iter().flatten();
        let says = says
            .filter(|d| d["lang"] == "en")
            .find_map(|d| d["value"].as_str())
            .unwrap_or_default();
        if field("vulnStatus")? == "Rejected" || other.is_some_and(|re| re.is_match(says)) {
            continue;
        }
        let affected = cve["affected"].as_array().into_iter().flatten();
        let affected = affected.flat_map(|a| a["affectedData"].as_array().into_iter().flatten());
        let (mut ranges, mut is_it, mut names_fix) = (vec![], false, false);
        for product in affected {
            let called = product["product"].as_str().unwrap_or_default();
            let called = called.to_lowercase();
            if called != "n/a" && !products.contains(&called.as_str()) {
                continue;
            }
            is_it = true;
            let versions = product["versions"]
                .as_array()
                .map_or(&[][..], Vec::as_slice);
            let (spans, fix) = record_ranges(versions);
            names_fix |= fix;
            ranges.extend(spans);
        }
        if !is_it {
            continue;
        }
        let what = says.lines().next().unwrap_or_default();
        let what = what.split(". ").next().unwrap_or_default();
        let what: String = what.trim_end_matches('.').chars().take(300).collect();
        let mut text = format!("{id} {what}");
        let fixed: Vec<_> = ranges.iter().filter_map(|r: &Span| r.1.as_ref()).collect();
        let last = ranges.iter().filter_map(|r| r.2.as_ref()).max();
        if !fixed.is_empty() {
            let fixed: Vec<_> = fixed.into_iter().map(|f| dotted(f)).collect();
            text += &format!(", fixed in {}", fixed.join(", "));
        } else if let Some(last) = last {
            text += &format!(", open up to {}", dotted(last));
        }
        let tags = cve["cveTags"].to_string();
        if tags.contains("\"disputed\"") {
            text += ", which is disputed";
        }
        let published = field("published")?;
        out.push(Advisory {
            id: id.into(),
            epoch: published
                .parse::<chrono::NaiveDateTime>()?
                .and_utc()
                .timestamp(),
            rank: severity(record_score(&cve["metrics"])).into(),
            text: one_line(&text),
            url: format!("https://www.cve.org/CVERecord?id={id}"),
            unfixed: !names_fix && !ranges.is_empty(),
            ranges,
        });
    }
    Ok(out)
}

/// The affected versions of a record, and whether it names a release or a commit with the fix.
fn record_ranges(versions: &[Value]) -> (Vec<Span>, bool) {
    let part = |v: &Value, key: &str| {
        let part = v[key].as_str().unwrap_or_default().trim();
        re!(r"^v?[0-9]+(\.[0-9]+)*$")
            .is_match(part)
            .then(|| numbers(part))
    };
    let of = |status: &'static str| versions.iter().filter(move |v| v["status"] == status);
    let safe: Vec<_> = of("unaffected").collect();
    let mut spans = vec![];
    for v in of("affected") {
        // GitHub writes the range into the version itself, as in "< 1.23.5" or ">= 1.2, < 1.4".
        let written = v["version"].as_str().unwrap_or_default();
        let bound = |sign: &str| {
            let mut parts = written.split(',').map(str::trim);
            let rest = parts.find_map(|p| p.strip_prefix(sign))?.trim();
            re!(r"^[0-9]+(\.[0-9]+)*$")
                .is_match(rest)
                .then(|| numbers(rest))
        };
        let only = part(v, "version");
        let low = only.clone().or_else(|| bound(">=")).unwrap_or(vec![0]);
        let last = part(v, "lessThanOrEqual").or_else(|| bound("<="));
        let next = |last: &Vec<u64>| {
            let safe = safe.iter().filter_map(|s| part(s, "version"));
            safe.filter(|s| s > last).min()
        };
        let below = part(v, "lessThan").or_else(|| bound("<"));
        let fixed = below.or_else(|| last.as_ref().and_then(next));
        // A version with no range beside it is that version alone.
        let last = last.or(only).filter(|_| fixed.is_none());
        if fixed.is_some() || last.is_some() {
            spans.push(Span(low, fixed, last));
        }
    }
    let fix = !safe.is_empty() || spans.iter().any(|s| s.1.is_some());
    (spans, fix)
}

/// The highest score of the newest scale a record is scored on.
fn record_score(metrics: &Value) -> f64 {
    let scales = ["cvssMetricV40", "cvssMetricV31", "cvssMetricV30"];
    let scores = |scale| {
        let given = metrics[scale].as_array().into_iter().flatten();
        given.filter_map(|m| m["cvssData"]["baseScore"].as_f64())
    };
    let best = |scale| scores(scale).max_by(f64::total_cmp);
    scales.into_iter().find_map(best).unwrap_or(0.0)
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
/// 8.0.mysql_aurora.3.04.2, and the last part names the release.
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
    let one_line = rt == "rust" || recorded(rt).is_some();
    if !own.is_empty() || one_line || in_bulk(rt) {
        let hit = if own.is_empty() {
            a.ranges.iter().any(hit)
        } else {
            own.into_iter().any(hit)
        };
        if !hit && a.unfixed {
            let says = "a version the record says nothing about";
            return Some((Status::Unknown, says.into()));
        }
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
            unfixed: false,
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
        assert_eq!(status("php", "8.4-fpm", &a), Some(Status::Maybe));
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
            ("3.13.0", "3.14.0"),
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

    fn record(id: &str, says: &str, product: &str, versions: Value) -> Value {
        serde_json::json!({"cve": {
            "id": id,
            "vulnStatus": "Deferred",
            "published": "2026-12-09T09:15:52.827",
            "descriptions": [{"lang": "es", "value": "Otra"}, {"lang": "en", "value": says}],
            "cveTags": [],
            "affected": [{"affectedData": [{"product": product, "versions": versions}]}],
            "metrics": {
                "cvssMetricV40": [{"cvssData": {"baseScore": 7.1}}],
                "cvssMetricV31": [{"cvssData": {"baseScore": 9.8}}],
            },
        }})
    }

    fn read_records(name: &str, all: &[Value]) -> Vec<Advisory> {
        let body = serde_json::json!({ "vulnerabilities": all }).to_string();
        records(name, &body).unwrap()
    }

    #[test]
    fn a_record_gives_its_versions_in_four_forms() {
        use serde_json::json;
        let affected = |range: Value| {
            let mut range = range;
            range["status"] = "affected".into();
            range
        };
        let safe = |v: &str| json!({"version": v, "status": "unaffected"});
        let open = |versions: Value| {
            let all = [record("CVE-2026-1", "x", "Syncthing", versions)];
            let a = read_records("syncthing", &all).remove(0);
            ["1.9.0", "1.30.0", "2.1.0", "2.3.0"].map(|v| status("syncthing", v, &a))
        };
        let (yes, unknown) = (Some(Status::Yes), Some(Status::Unknown));
        let below = affected(json!({"version": "1.12.0", "lessThan": "2.3.0"}));
        assert_eq!(open(json!([below])), [None, yes, yes, None]);
        let written = affected(json!({"version": "< 1.23.5"}));
        assert_eq!(open(json!([written])), [yes, None, None, None]);
        let upto = affected(json!({"version": "0", "lessThanOrEqual": "2.1.0"}));
        assert_eq!(open(json!([upto])), [yes, yes, yes, unknown]);
        assert_eq!(open(json!([upto, safe("2.1.1")])), [yes, yes, yes, None]);
        // A fix named by its commit alone, whose release the record does not give.
        assert_eq!(open(json!([upto, safe("6f1eb164")])), [yes, yes, yes, None]);
        let one = affected(json!({"version": "2.1.0"}));
        assert_eq!(open(json!([one])), [unknown, unknown, yes, unknown]);
    }

    #[test]
    fn a_record_of_another_program_is_left_out() {
        let versions = serde_json::json!([
            {"version": "0", "lessThanOrEqual": "9.9.9", "status": "affected"}
        ]);
        let of = |says: &str, product: &str| record("CVE-2026-1", says, product, versions.clone());
        let servers = [
            "Syncthing relay pool server (strelaypoolsrv) through 2.3.0 contains a hole.",
            "strelaysrv before 2.3.0 contains a hole.",
            "Syncthing discovery server through 2.3.0 contains a hole.",
        ];
        let all = servers.map(|says| of(says, "syncthing"));
        assert!(read_records("syncthing", &all).is_empty());
        let own = of(
            "Syncthing trusts a relay server it connects to.",
            "syncthing",
        );
        assert_eq!(read_records("syncthing", &[own]).len(), 1);
        let all = ["RustDesk Server Pro", "rustdesk-api"].map(|p| of("RustDesk", p));
        assert!(read_records("rustdesk", &all).is_empty());
        assert!(records("rustdesk", r#"{"vulnerabilities": []}"#).is_err());
    }

    #[test]
    fn a_record_reads_in_one_line() {
        let versions = serde_json::json!([
            {"version": "0", "lessThanOrEqual": "1.4.8", "status": "affected"}
        ]);
        let says = "Client 1.4 trusts its server. More words.\n\nThis affects 1.4.8.";
        let mut disputed = record("CVE-2026-1", says, "RustDesk Client", versions);
        disputed["cve"]["cveTags"] = serde_json::json!([{"tags": ["disputed"]}]);
        let a = read_records("rustdesk", &[disputed]).remove(0);
        assert_eq!(
            a.text,
            "CVE-2026-1 Client 1.4 trusts its server, open up to 1.4.8, which is disputed"
        );
        assert_eq!(a.rank, "high");
        assert_eq!(a.url, "https://www.cve.org/CVERecord?id=CVE-2026-1");
    }

    #[test]
    fn nginx_latest_is_the_odd_line() {
        let a = advisory(&[("1.28.0", "1.30.9")]);
        assert_eq!(status("nginx", "stable-alpine", &a), Some(Status::Maybe));
        assert_eq!(status("nginx", "latest", &a), None);
        assert_eq!(status("nginx", "1.28.0", &a), Some(Status::Yes));
    }
}
