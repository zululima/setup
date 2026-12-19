//! Paths, commands and dates the other files share.

use std::error::Error;
use std::ffi::OsStr;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::LazyLock;
use std::sync::atomic::{AtomicU32, Ordering};
use std::{env, fs};

pub type Res<T> = Result<T, Box<dyn Error>>;

pub const DAY: i64 = 86400;
pub const WEEK: i64 = 7 * DAY;

/// A regular expression compiled once, where it is used.
macro_rules! re {
    ($pattern:expr) => {{
        static RE: std::sync::LazyLock<regex::Regex> =
            std::sync::LazyLock::new(|| regex::Regex::new($pattern).unwrap());
        &*RE
    }};
}
pub(crate) use re;

fn setting(name: &str, default: &str) -> PathBuf {
    env::var_os(name)
        .filter(|v| !v.is_empty())
        .map_or_else(|| home(default), PathBuf::from)
}

/// A path with a leading ~/ filled in.
pub fn home(path: &str) -> PathBuf {
    let home = || PathBuf::from(env::var_os("HOME").expect("HOME is set"));
    match path.strip_prefix('~') {
        Some(rest) => home().join(rest.trim_start_matches('/')),
        None => PathBuf::from(path),
    }
}

pub static STATE: LazyLock<PathBuf> =
    LazyLock::new(|| setting("SECURITY_NEWS_STATE", "~/.local/state/claude-security-news"));
pub static WATCH: LazyLock<PathBuf> =
    LazyLock::new(|| setting("SECURITY_NEWS_LIST", "~/.claude/security-news/watch.json"));
pub static PROJECTS: LazyLock<PathBuf> = LazyLock::new(|| setting("PROJECTS_DIR", "~/Projects"));
pub static NOW: LazyLock<i64> = LazyLock::new(|| chrono::Utc::now().timestamp());

pub fn curl(url: &str, args: &[&str], timeout: u32) -> Res<Vec<u8>> {
    let r = Command::new("curl")
        .args(["-fsSL", "--max-time", &timeout.to_string()])
        .args(args)
        .arg(url)
        .output()?;
    if !r.status.success() {
        return Err(format!("{url}: {}", String::from_utf8_lossy(&r.stderr).trim()).into());
    }
    Ok(r.stdout)
}

/// Fetches many addresses at once; one that failed gives None.
pub fn curl_all(urls: &[String]) -> Res<Vec<Option<Vec<u8>>>> {
    let folder = Folder::new()?;
    let at = |i: usize| folder.0.join(i.to_string());
    let config: String = urls
        .iter()
        .enumerate()
        .map(|(i, u)| format!("url = \"{u}\"\noutput = \"{}\"\n", at(i).display()))
        .collect();
    let mut child = Command::new("curl")
        .args([
            "-fsSL",
            "--parallel",
            "--parallel-max",
            "8",
            "--max-time",
            "120",
            "-K",
            "-",
        ])
        .stdin(Stdio::piped())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()?;
    child
        .stdin
        .take()
        .expect("stdin is piped")
        .write_all(config.as_bytes())?;
    child.wait()?;
    Ok((0..urls.len()).map(|i| fs::read(at(i)).ok()).collect())
}

/// A folder in STATE that goes when it is dropped. A fetch clears those a killed one left.
pub struct Folder(pub PathBuf);

impl Folder {
    pub fn new() -> Res<Folder> {
        static COUNT: AtomicU32 = AtomicU32::new(0);
        let n = COUNT.fetch_add(1, Ordering::Relaxed);
        let path = STATE.join(format!("tmp-{}-{n}", std::process::id()));
        fs::create_dir(&path)?;
        Ok(Folder(path))
    }

    pub fn clear_old() {
        for entry in fs::read_dir(&*STATE).into_iter().flatten().flatten() {
            if entry.file_name().to_string_lossy().starts_with("tmp-") {
                let _ = fs::remove_dir_all(entry.path());
            }
        }
    }
}

impl Drop for Folder {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

/// What a git command prints, or None when it fails.
pub fn git<A: AsRef<OsStr>>(repo: &Path, args: impl IntoIterator<Item = A>) -> Option<String> {
    let r = Command::new("git")
        .arg("-C")
        .arg(repo)
        .args(args)
        .output()
        .ok()?;
    r.status
        .success()
        .then(|| String::from_utf8_lossy(&r.stdout).into_owned())
}

pub fn write(name: &str, text: &str) -> Res<()> {
    let part = STATE.join(format!("{name}.part"));
    fs::write(&part, text)?;
    Ok(fs::rename(part, STATE.join(name))?)
}

pub fn read(name: &str) -> String {
    fs::read_to_string(STATE.join(name)).unwrap_or_default()
}

pub fn load<T: serde::de::DeserializeOwned + Default>(name: &str) -> T {
    serde_json::from_str(&read(name)).unwrap_or_default()
}

pub fn modified(path: &Path) -> Option<i64> {
    let at = fs::metadata(path).ok()?.modified().ok()?;
    Some(chrono::DateTime::<chrono::Utc>::from(at).timestamp())
}

/// The local date of a moment, or "undated" for one no feed gives.
pub fn day(epoch: i64) -> String {
    match chrono::DateTime::from_timestamp(epoch, 0) {
        Some(at) if epoch != 0 => at.with_timezone(&chrono::Local).format("%F").to_string(),
        _ => "undated".into(),
    }
}

/// The first four numbers in a text.
pub fn numbers(text: &str) -> Vec<u64> {
    re!("[0-9]+")
        .find_iter(text)
        .take(4)
        .map(|n| int(n.as_str()))
        .collect()
}

pub fn int(digits: &str) -> u64 {
    digits.parse().unwrap_or(u64::MAX)
}

pub fn dotted(numbers: &[u64]) -> String {
    numbers
        .iter()
        .map(u64::to_string)
        .collect::<Vec<_>>()
        .join(".")
}

pub fn one_line(text: &str) -> String {
    text.split_whitespace().collect::<Vec<_>>().join(" ")
}

/// What a piece of HTML says, in one line.
pub fn plain(html: &str) -> String {
    one_line(&entities(&re!(r"<[^>]*>").replace_all(html, " ")))
}

pub fn entities(text: &str) -> String {
    let named = [
        ("&lt;", "<"),
        ("&gt;", ">"),
        ("&quot;", "\""),
        ("&#39;", "'"),
        ("&#039;", "'"),
        ("&nbsp;", " "),
        ("&#160;", " "),
        ("&amp;", "&"),
    ];
    named
        .iter()
        .fold(text.to_string(), |t, (from, to)| t.replace(from, to))
}

/// The items in their first order, each once.
pub fn unique<T: PartialEq>(items: impl IntoIterator<Item = T>) -> Vec<T> {
    let mut out = Vec::new();
    for i in items {
        if !out.contains(&i) {
            out.push(i);
        }
    }
    out
}

/// The value of a key in a list of pairs that keeps the order its keys came in.
pub fn slot<K: PartialEq, V: Default>(pairs: &mut Vec<(K, V)>, key: K) -> &mut V {
    let i = pairs
        .iter()
        .position(|(k, _)| *k == key)
        .unwrap_or_else(|| {
            pairs.push((key, V::default()));
            pairs.len() - 1
        });
    &mut pairs[i].1
}
