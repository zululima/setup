//! The advisories of the runtimes, and which of them touch a version.

use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::process::Command;

use chrono::DateTime;
use serde::{Deserialize, Serialize};
use serde_json::Value;

use crate::tools::*;

pub const RUNTIMES: [&str; 4] = ["node", "php", "rust", "nginx"];
pub const RANKS: [&str; 4] = ["critical", "high", "medium", "low"];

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
    if matches!(rt, "php" | "nginx") { 2 } else { 1 }
}

pub fn feed(rt: &str) -> Res<Vec<Advisory>> {
    match rt {
        "node" => node(),
        "php" => github("php/php-src", 2),
        "rust" => github("rust-lang/rust", 1),
        _ => nginx(),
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

fn node() -> Res<Vec<Advisory>> {
    let xml = curl("https://nodejs.org/en/feed/vulnerability.xml", &[], 20)?;
    let xml = String::from_utf8_lossy(&xml);
    let mut posts: BTreeMap<String, Vec<String>> = load("node-posts.json");
    let mut items = vec![];
    for block in re!(r"(?s)<item>(.*?)</item>").captures_iter(&xml) {
        let field = |name: &str| -> Res<String> {
            let (open, close) = (format!("<{name}>"), format!("</{name}>"));
            let rest = block[1]
                .split_once(&open)
                .and_then(|(_, rest)| rest.split_once(&close));
            let value = rest
                .ok_or_else(|| format!("a Node post has no {name}"))?
                .0
                .trim();
            Ok(value
                .trim_start_matches("<![CDATA[")
                .trim_end_matches("]]>")
                .to_string())
        };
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
    // The page gives no dates, so an entry counts from the first fetch that saw it.
    let known = read("nginx-seen");
    let mut seen: BTreeMap<String, i64> = known
        .lines()
        .filter_map(|l| l.split_once('\t'))
        .map(|(id, at)| (id.into(), at.parse().unwrap_or(0)))
        .collect();
    let first = seen.is_empty();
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
        let epoch = *seen
            .entry(id.clone())
            .or_insert(if first { 0 } else { *NOW });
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
    write(
        "nginx-seen",
        &seen
            .iter()
            .map(|(id, at)| format!("{id}\t{at}\n"))
            .collect::<String>(),
    )?;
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
    let stated = re!(r"^[v^~]?([0-9]+(?:\.[0-9]+){0,2})(?:[^0-9.]|$)").captures(version);
    let mut given = stated.map_or(vec![], |c| numbers(&c[1]));
    let line = head(&given, n).to_vec();
    if given.len() < 3 {
        let odd = u64::from(!version.starts_with("stable"));
        let built = |f: &&Vec<u64>| {
            head(f, given.len()) == given && (rt != "nginx" || !given.is_empty() || f[1] % 2 == odd)
        };
        if a.ranges
            .iter()
            .filter_map(|r| r.1.as_ref())
            .any(|f| built(&f))
        {
            return Some((
                Status::Maybe,
                format!("unless it was built again since {}", day(a.epoch)),
            ));
        }
        given.resize(3, 1_000_000);
    }
    let own: Vec<_> = a
        .ranges
        .iter()
        .filter(|r| r.1.as_ref().is_some_and(|f| head(f, n) == head(&given, n)))
        .collect();
    let hit = |Span(low, fixed, upto): &Span| {
        let below = fixed
            .as_ref()
            .map(|f| given < *f)
            .or(upto.as_ref().map(|u| given <= *u));
        *low <= given && below == Some(true)
    };
    if !own.is_empty() || rt == "rust" {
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

    #[test]
    fn nginx_latest_is_the_odd_line() {
        let a = advisory(&[("1.28.0", "1.30.9")]);
        assert_eq!(status("nginx", "stable-alpine", &a), Some(Status::Maybe));
        assert_eq!(status("nginx", "latest", &a), None);
        assert_eq!(status("nginx", "1.28.0", &a), Some(Status::Yes));
    }
}
