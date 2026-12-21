//! The list of what you maintain, and the versions each entry runs and installs.

use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::Mutex;
use std::time::{Duration, Instant};
use std::{fs, thread};

use serde::Deserialize;
use serde_json::Value;

use crate::tools::*;

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Service {
    pub name: String,
    #[serde(default, rename = "where")]
    pub place: String,
    checkout: Option<String>,
    branch: Option<String>,
    #[serde(default)]
    only: Vec<String>,
    #[serde(default)]
    leave_out: Vec<String>,
    #[serde(default)]
    runs: BTreeMap<String, Value>,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Watch {
    services: Vec<Service>,
}

impl Service {
    pub fn repo(&self) -> Option<PathBuf> {
        self.checkout.as_deref().filter(|c| !c.is_empty()).map(home)
    }

    /// Whether the entry names a checkout that this computer lacks.
    pub fn is_elsewhere(&self) -> bool {
        self.repo().is_some_and(|r| !r.join(".git").exists())
    }
}

/// The entries of the list, or None when there is no list yet.
pub fn watch_list() -> Res<Option<Vec<Service>>> {
    if !WATCH.exists() {
        return Ok(None);
    }
    let at = WATCH.display();
    let text = fs::read_to_string(&*WATCH).map_err(|e| format!("{at} cannot be read: {e}"))?;
    let list: Watch =
        serde_json::from_str(&text).map_err(|e| format!("{at} cannot be read: {e}"))?;
    Ok(Some(list.services))
}

/// A runtime or service an entry runs, with the file that says so, or "" for the list itself.
#[derive(Clone, PartialEq, Eq, PartialOrd, Ord)]
pub struct Use {
    pub service: String,
    pub name: String,
    pub version: String,
    pub file: String,
}

/// A package a lock file installs.
pub struct Package {
    pub service: String,
    pub eco: &'static str,
    pub name: String,
    pub version: String,
    pub file: String,
    pub dev: bool,
}

#[derive(Default)]
pub struct Inventory {
    pub uses: Vec<Use>,
    pub packages: Vec<Package>,
    /// What could not be read, by entry.
    pub gaps: HashMap<String, Vec<String>>,
    /// The commit each entry was read at.
    pub read_at: HashMap<String, String>,
}

/// Fetches each listed checkout every 6 hours, without ever asking for a password.
pub fn fetch_checkouts(services: &[Service]) -> Res<Vec<String>> {
    let mut done: BTreeMap<String, i64> = load("pulled.json");
    let repos: BTreeSet<PathBuf> = services
        .iter()
        .filter(|s| !s.is_elsewhere())
        .filter_map(Service::repo)
        .collect();
    let due: Vec<PathBuf> = repos
        .into_iter()
        .filter(|r| *NOW - done.get(&r.display().to_string()).unwrap_or(&0) >= 6 * 3600)
        .filter(|r| git(r, ["remote", "get-url", "origin"]).is_some())
        .collect();
    let (left, bad) = (Mutex::new(due.iter()), Mutex::new(Vec::new()));
    let work = || {
        while let Some(repo) = { left.lock().unwrap().next() } {
            if !fetch_origin(repo) {
                bad.lock().unwrap().push(repo);
            }
        }
    };
    thread::scope(|s| (0..4).for_each(|_| drop(s.spawn(work))));
    let mut bad = bad.into_inner().expect("no fetch panics");
    bad.sort();
    for repo in due.iter().filter(|r| !bad.contains(r)) {
        done.insert(repo.display().to_string(), *NOW);
    }
    write("pulled.json", &serde_json::to_string(&done)?)?;
    let names: Vec<_> = bad
        .iter()
        .filter_map(|r| r.file_name())
        .map(|n| n.to_string_lossy())
        .collect();
    Ok(if names.is_empty() {
        vec![]
    } else {
        vec![format!("git fetch in {}", names.join(", "))]
    })
}

fn fetch_origin(repo: &Path) -> bool {
    let child = Command::new("git")
        .arg("-C")
        .arg(repo)
        .args(["fetch", "--quiet", "origin"])
        .env("GIT_TERMINAL_PROMPT", "0")
        .env(
            "GIT_SSH_COMMAND",
            "ssh -o BatchMode=yes -o ConnectTimeout=10",
        )
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn();
    let Ok(mut child) = child else { return false };
    let start = Instant::now();
    loop {
        match child.try_wait() {
            Ok(Some(status)) => return status.success(),
            Ok(None) if start.elapsed() < Duration::from_secs(120) => {
                thread::sleep(Duration::from_millis(100))
            }
            _ => {
                let _ = child.kill();
                let _ = child.wait();
                return false;
            }
        }
    }
}

struct Blob {
    repo: PathBuf,
    sha: String,
    path: String,
}

/// Every file of a commit, submodules at the commit they are pinned to.
fn files(repo: &Path, rev: &str, prefix: &str, out: &mut Vec<Blob>) {
    let tree = git(repo, ["ls-tree", "-r", "-z", rev]).unwrap_or_default();
    for entry in tree.split('\0') {
        let Some((meta, path)) = entry.split_once('\t') else {
            continue;
        };
        let sha = meta.rsplit(' ').next().unwrap_or_default();
        if !meta.starts_with("160000") {
            out.push(Blob {
                repo: repo.into(),
                sha: sha.into(),
                path: format!("{prefix}{path}"),
            });
        } else if repo.join(path).join(".git").exists() {
            files(&repo.join(path), sha, &format!("{prefix}{path}/"), out);
        }
    }
}

type Installed = Vec<(String, String, bool)>;

fn text<'a>(value: &'a Value, key: &str) -> Res<&'a str> {
    value[key]
        .as_str()
        .ok_or_else(|| format!("an entry has no {key}").into())
}

fn docker_images(file: &str) -> Vec<(String, String)> {
    let args: HashMap<_, _> = re!(r#"(?im)^\s*ARG\s+(\w+)=["']?([^\s"']+)"#)
        .captures_iter(file)
        .map(|c| (c[1].to_string(), c[2].to_string()))
        .collect();
    let fill = |image: &str| {
        let mut image = image.to_string();
        for _ in 0..5 {
            image = re!(r"\$\{(\w+)(?::-([^}]*))?\}|\$(\w+)")
                .replace_all(&image, |c: &regex::Captures| {
                    let name = c.get(1).or(c.get(3)).map_or("", |m| m.as_str());
                    let default = c.get(2).map_or("", |m| m.as_str());
                    args.get(name).map_or(default, String::as_str).to_string()
                })
                .into_owned();
        }
        image
    };
    let image = re!(concat!(
        r"(?i)^(?:docker\.io/)?(?:library/)?",
        r"(node|php|rust|python|golang|nginx|mysql|mariadb|postgres|redis|ruby)(?::([^@\s]+))?(?:@\S+)?$"
    ));
    re!(r"(?im)^\s*FROM\s+(?:--platform=\S+\s+)?(\S+)")
        .captures_iter(file)
        .filter_map(|from| {
            let filled = fill(&from[1]);
            let c = image.captures(&filled)?;
            let name = c[1].to_lowercase().replace("golang", "go");
            Some((name, c.get(2).map_or("latest", |m| m.as_str()).to_string()))
        })
        .collect()
}

fn npm_lock(file: &str) -> Res<Installed> {
    let doc: Value = serde_json::from_str(file)?;
    let is = |p: &Value, key: &str| p[key].as_bool() == Some(true);
    let mut out = vec![];
    if let Some(packages) = doc["packages"].as_object() {
        for (path, p) in packages {
            let Some((_, name)) = path.rsplit_once("node_modules/") else {
                continue;
            };
            if let Some(version) = p["version"].as_str().filter(|_| !is(p, "link")) {
                let name = p["name"].as_str().unwrap_or(name);
                out.push((
                    name.into(),
                    version.into(),
                    is(p, "dev") || is(p, "devOptional"),
                ));
            }
        }
        return Ok(out);
    }
    let mut todo = vec![&doc["dependencies"]];
    while let Some(deps) = todo.pop() {
        for (name, p) in deps.as_object().into_iter().flatten() {
            if let Some(version) = p["version"].as_str() {
                out.push((name.clone(), version.into(), is(p, "dev")));
            }
            todo.push(&p["dependencies"]);
        }
    }
    Ok(out)
}

fn pnpm_lock(file: &str) -> Res<Installed> {
    Ok(file
        .lines()
        .skip_while(|l| *l != "packages:")
        .skip(1)
        .take_while(|l| l.is_empty() || l.starts_with(char::is_whitespace))
        .filter_map(|l| re!(r"^  '?/?((?:@[^/\s]+/)?[^@\s'(]+)@([^\s'(:]+)").captures(l))
        .map(|c| (c[1].into(), c[2].into(), false))
        .collect())
}

fn composer_lock(file: &str) -> Res<Installed> {
    let doc: Value = serde_json::from_str(file)?;
    let mut out = vec![];
    for (field, dev) in [("packages", false), ("packages-dev", true)] {
        for p in doc[field].as_array().into_iter().flatten() {
            out.push((
                text(p, "name")?.to_lowercase(),
                text(p, "version")?.into(),
                dev,
            ));
        }
    }
    Ok(out)
}

fn cargo_lock(file: &str) -> Res<Installed> {
    let block = |block: &str| {
        let fields: HashMap<_, _> = re!(r#"(?m)^(name|version|source) = "(.*)""#)
            .captures_iter(block)
            .map(|c| (c[1].to_string(), c[2].to_string()))
            .collect();
        fields
            .get("source")
            .filter(|s| s.starts_with("registry+"))?;
        Some((
            fields.get("name")?.clone(),
            fields.get("version")?.clone(),
            false,
        ))
    };
    Ok(file
        .split("[[package]]")
        .skip(1)
        .filter_map(block)
        .collect())
}

fn swift_lock(file: &str) -> Res<Installed> {
    let doc: Value = serde_json::from_str(file)?;
    let pins = doc["pins"].as_array().or(doc["object"]["pins"].as_array());
    let mut out = vec![];
    for p in pins.into_iter().flatten() {
        if let Some(version) = p["state"]["version"].as_str() {
            let at = p["location"]
                .as_str()
                .map_or_else(|| text(p, "repositoryURL"), Ok)?;
            let at = re!(r"^(https?://|ssh://)?(git@)?|\.git$|/$").replace_all(at, "");
            out.push((
                at.replace("github.com:", "github.com/").to_lowercase(),
                version.into(),
                false,
            ));
        }
    }
    Ok(out)
}

type Lock = (&'static str, fn(&str) -> Res<Installed>);

fn lock_file(base: &str) -> Option<Lock> {
    Some(match base {
        "package-lock.json" => ("npm", npm_lock),
        "pnpm-lock.yaml" => ("npm", pnpm_lock),
        "composer.lock" => ("Packagist", composer_lock),
        "Cargo.lock" => ("crates.io", cargo_lock),
        "Package.resolved" => ("SwiftURL", swift_lock),
        _ => return None,
    })
}

const NOT_READ: [&str; 12] = [
    "yarn.lock",
    "bun.lock",
    "go.mod",
    "requirements.txt",
    "poetry.lock",
    "uv.lock",
    "Pipfile.lock",
    "Gemfile.lock",
    "pubspec.lock",
    "gradle.lockfile",
    "libs.versions.toml",
    "mix.lock",
];

fn under(path: &str, folders: &[String]) -> bool {
    folders.iter().any(|f| {
        let rest = path.strip_prefix(f.trim_end_matches('/'));
        rest.is_some_and(|r| r.is_empty() || r.starts_with('/'))
    })
}

fn stated(version: &Value) -> String {
    match version {
        Value::Null => String::new(),
        Value::String(s) => s.clone(),
        other => other.to_string(),
    }
}

pub fn inventory(services: &[Service]) -> Inventory {
    let mut all = Inventory::default();
    for s in services {
        look(s, &mut all);
    }
    all
}

fn look(s: &Service, all: &mut Inventory) {
    let name = &s.name;
    let uses = |rt: &str, version: &str, file: &str| Use {
        service: name.clone(),
        name: rt.into(),
        version: version.into(),
        file: file.into(),
    };
    let gaps = all.gaps.entry(name.clone()).or_default();
    let checkout = s.checkout.as_deref().unwrap_or_default();
    if s.is_elsewhere() {
        gaps.push(format!(
            "{checkout} is not on this machine, so nothing of this entry is checked here"
        ));
        return;
    }
    let runs: BTreeMap<String, String> = s
        .runs
        .iter()
        .map(|(k, v)| (k.to_lowercase(), stated(v)))
        .collect();
    all.uses.extend(runs.iter().map(|(k, v)| uses(k, v, "")));
    let Some(repo) = s.repo() else { return };

    let tries = match &s.branch {
        Some(b) => vec![format!("origin/{b}"), b.clone()],
        None => ["origin/HEAD", "origin/main", "origin/master", "HEAD"]
            .map(String::from)
            .to_vec(),
    };
    let known = |t: &String| {
        git(
            &repo,
            ["rev-parse", "-q", "--verify", &format!("{t}^{{commit}}")],
        )
        .is_some()
    };
    let Some(rev) = tries.into_iter().find(known) else {
        let what = s
            .branch
            .as_ref()
            .map_or("commit".into(), |b| format!("branch {b}"));
        gaps.push(format!("no {what} in {checkout}"));
        return;
    };
    let commit = git(&repo, ["log", "-1", "--format=%h of %cs", &rev]).unwrap_or_default();
    all.read_at
        .insert(name.clone(), format!("{rev}, {}", commit.trim()));

    let (mut found, mut blobs) = (BTreeSet::new(), vec![]);
    files(&repo, &rev, "", &mut blobs);
    for b in blobs {
        let base = b.path.rsplit('/').next().unwrap_or_default();
        if re!(r"(^|/)(node_modules|vendor|alternatives|refs|examples?)/").is_match(&b.path)
            || under(&b.path, &s.leave_out)
            || !s.only.is_empty() && !under(&b.path, &s.only)
        {
            continue;
        }
        if NOT_READ.contains(&base) {
            gaps.push(format!("{} is not read", b.path));
            continue;
        }
        let docker = base.starts_with("Dockerfile") || base.ends_with(".Dockerfile");
        let toolchain = base.starts_with("rust-toolchain");
        let version = [".nvmrc", ".node-version", ".python-version"].contains(&base);
        if !(docker || toolchain || version || lock_file(base).is_some()) {
            continue;
        }
        let mut read = || -> Res<()> {
            let file = git(&b.repo, ["cat-file", "blob", &b.sha])
                .ok_or("its commit is not on this machine")?;
            if docker {
                found.extend(
                    docker_images(&file)
                        .iter()
                        .map(|(rt, v)| uses(rt, v, &b.path)),
                );
            } else if let Some((eco, parse)) = lock_file(base) {
                all.packages.extend(
                    parse(&file)?
                        .into_iter()
                        .map(|(pkg, version, dev)| Package {
                            service: name.clone(),
                            eco,
                            name: pkg,
                            version,
                            file: b.path.clone(),
                            dev,
                        }),
                );
            } else if toolchain {
                let channel = re!(r#"channel\s*=\s*"([^"]+)""#).captures(&file);
                let channel = channel
                    .or_else(|| re!(r"^\s*([\w.-]+)").captures(&file))
                    .ok_or("it names no channel")?;
                found.insert(uses("rust", &channel[1], &b.path));
            } else {
                let rt = if base.contains("python") {
                    "python"
                } else {
                    "node"
                };
                found.insert(uses(rt, file.trim(), &b.path));
            }
            Ok(())
        };
        if let Err(e) = read() {
            gaps.push(format!("{} cannot be read: {e}", b.path));
        }
    }
    all.uses
        .extend(found.into_iter().filter(|u| !runs.contains_key(&u.name)));
}
