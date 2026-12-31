//! How long Claude Code took to answer each prompt, and where that time went.
//!
//! Reads the transcripts under ~/.claude/projects, writes one line per prompt to
//! ~/.claude/dream/reply-times/<YYYY-MM>.jsonl, which outlives the transcripts, and prints a report
//! over that whole log. A line holds times, counts and tool names, never what was said.
//! reply-times.sh beside this file builds it and says how to run it.
//!
//! A reply runs from the prompt to the end of Claude's last message before the next one, or before a
//! background task woke the session. An open question of Claude's takes no time. "Model" is the time
//! a response was on its way, "tools" the time a call ran or waited to run, "other" the rest. Calls
//! sent in one batch write their results in order, so a call counts only the time from the result
//! before its own: a Read that waited for a long command in its batch costs next to nothing.

use std::collections::{BTreeMap, HashMap, HashSet};
use std::fs::{self, File};
use std::io::{BufRead, BufReader, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::time::{SystemTime, UNIX_EPOCH};

const DAY: f64 = 86400.0;
const WEEKS: i64 = 8;
const THREADS: usize = 4;
/// A transcript of the other computer can arrive days after its last line was written.
const LATE: f64 = 14.0 * DAY;
/// A pause this long is a Mac asleep, a usage limit or a prompt nobody answered.
const LEFT_OUT: f64 = 1800.0;
const ASKS: [&str; 5] = [
    "AskUserQuestion",
    "ExitPlanMode",
    "mcp__ccd_directory__request_directory",
    "mcp__claude-in-chrome__request_credentials",
    "mcp__computer-use__request_access",
];
const APP: &str = "claude-desktop";

// JSON, kept as the text it has in the file and taken apart only where a field is asked for.

fn end_of(s: &[u8], mut i: usize) -> Option<usize> {
    match *s.get(i)? {
        b'"' => loop {
            i += 1;
            match *s.get(i)? {
                b'\\' => i += 1,
                b'"' => return Some(i + 1),
                _ => {}
            }
        },
        b'{' | b'[' => {
            let mut depth = 0;
            loop {
                match *s.get(i)? {
                    b'"' => {
                        i = end_of(s, i)?;
                        continue;
                    }
                    b'{' | b'[' => depth += 1,
                    b'}' | b']' => depth -= 1,
                    _ => {}
                }
                i += 1;
                if depth == 0 {
                    return Some(i);
                }
            }
        }
        _ => {
            while !matches!(s.get(i), None | Some(b',' | b'}' | b']' | b' ' | b'\n' | b'\r')) {
                i += 1;
            }
            Some(i)
        }
    }
}

/// The values of an array, or the keys and values of an object in turn. Empty for a cut-off line.
fn parts(raw: &str) -> Vec<&str> {
    let s = raw.as_bytes();
    let (mut out, mut i) = (Vec::new(), 1);
    if !matches!(s.first(), Some(b'{' | b'[')) {
        return out;
    }
    loop {
        while matches!(s.get(i), Some(b',' | b':' | b' ' | b'\n' | b'\r' | b'\t')) {
            i += 1;
        }
        match s.get(i) {
            Some(b'}' | b']') => return out,
            Some(_) => {}
            None => return Vec::new(),
        }
        match end_of(s, i) {
            Some(end) if end > i => {
                out.push(&raw[i..end]);
                i = end;
            }
            _ => return Vec::new(),
        }
    }
}

struct Object<'a>(Vec<&'a str>);

impl<'a> Object<'a> {
    fn new(raw: &'a str) -> Self {
        Object(if raw.starts_with('{') { parts(raw) } else { Vec::new() })
    }
    fn get(&self, key: &str) -> Option<&'a str> {
        let named = |k: &str| k.len() == key.len() + 2 && &k[1..k.len() - 1] == key;
        self.0.chunks_exact(2).find(|p| named(p[0])).map(|p| p[1]).filter(|v| *v != "null")
    }
    fn text(&self, key: &str) -> Option<&'a str> {
        self.get(key)?.strip_prefix('"')?.strip_suffix('"')
    }
    fn object(&self, key: &str) -> Object<'a> {
        Object::new(self.get(key).unwrap_or(""))
    }
    fn number(&self, key: &str) -> f64 {
        self.get(key).and_then(|v| v.parse().ok()).unwrap_or(0.0)
    }
    fn is(&self, key: &str) -> bool {
        self.get(key) == Some("true")
    }
}

// Dates, in UTC as the transcripts have them.

fn seconds(stamp: &str) -> Option<f64> {
    let field = |a: usize, b: usize| stamp.get(a..b)?.parse::<i64>().ok();
    let (y, m, d) = (field(0, 4)?, field(5, 7)?, field(8, 10)?);
    let (y, m) = if m > 2 { (y, m - 3) } else { (y - 1, m + 9) };
    let days = 365 * y + y / 4 - y / 100 + y / 400 + (153 * m + 2) / 5 + d - 719469;
    let clock = field(11, 13)? * 3600 + field(14, 16)? * 60;
    let rest: f64 = stamp.get(17..)?.trim_end_matches('Z').parse().ok()?;
    Some((days * 86400 + clock) as f64 + rest)
}

fn date(at: f64) -> String {
    let z = (at / DAY).floor() as i64 + 719468;
    let (era, doe) = (z / 146097, z % 146097);
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    format!("{:04}-{:02}-{:02}", yoe + era * 400 + i64::from(m <= 2), m, doy - (153 * mp + 2) / 5 + 1)
}

// What a transcript holds.

struct Call {
    response: String,
    start: f64,
    began: Option<f64>,
    end: f64,
    kind: String,
    light: bool,
    sandboxed: Option<bool>,
}

struct Turn {
    id: String,
    at: String,
    start: f64,
    app: String,
    mac: bool,
    model: String,
    effort: String,
    responses: HashMap<String, (f64, f64)>,
    output: HashMap<String, f64>,
    calls: Vec<Call>,
    back: Vec<f64>,
}

fn words(command: &str) -> Vec<String> {
    let plain = command.replace("\\n", " ").replace("\\t", " ");
    let inside = |c: char| c.is_ascii_alphanumeric() || "_./-".contains(c);
    let base = |w: &str| w.rsplit('/').next().unwrap_or("").to_string();
    plain.split(|c| !inside(c)).map(base).filter(|w| !w.is_empty()).collect()
}

fn kind_of(name: &str, command: &str) -> String {
    if name != "Bash" {
        return name.to_string();
    }
    let w = words(command);
    let any = |list: &[&str]| w.iter().any(|x| list.contains(&x.as_str()));
    let then = |heads: &[&str], tails: &[&str]| {
        let near = |i: usize| w[i + 1..].iter().take(5).any(|x| tails.contains(&x.as_str()));
        (0..w.len()).any(|i| heads.contains(&w[i].as_str()) && near(i))
    };
    let pause = |p: &[String]| p[0] == "sleep" && p[1].parse::<f64>().is_ok_and(|s| s >= 10.0);
    let packages = ["npm", "pnpm", "yarn", "bun"];
    let kind = if w.windows(2).any(pause) || then(&["gh"], &["watch"]) || any(&["--watch"]) {
        "waiting"
    } else if any(&["xcodebuild", "gradle", "gradlew", "makepkg"])
        || then(&["swift", "cargo", "vite", "make", "docker", "npm", "pnpm", "yarn", "bun"], &["build"])
    {
        "builds"
    } else if any(&["playwright", "vitest", "jest", "pytest", "tsc", "checks.mjs", "evals.mjs"])
        || then(&["swift", "cargo", "make"], &["test", "check"])
        || then(&packages, &["test", "lint", "check", "typecheck", "verify"])
    {
        "tests"
    } else if any(&["git", "gh"]) {
        "git and gh"
    } else if any(&["curl", "ssh", "rsync", "yt-dlp", "ollama"]) {
        "network"
    } else if any(&["python", "python3", "node", "npx", "deno", "ruby"]) {
        "Python or Node"
    } else if any(&["find", "rg", "recall.py"]) {
        "search"
    } else {
        "other"
    };
    format!("Bash: {kind}")
}

/// One simple command that does almost nothing, so its time is what the setup costs a call.
fn is_light(command: &str) -> bool {
    let first = command.split(' ').next().unwrap_or("");
    let light = ["cat", "ls", "head", "tail", "wc", "date", "sed", "grep", "jq", "echo", "stat", "pwd", "test"];
    command.len() < 250 && light.contains(&first) && !["|", ";", "&", "\\n"].iter().any(|x| command.contains(x))
}

fn covered(mut spans: Vec<(f64, f64)>) -> f64 {
    spans.sort_by(|a, b| a.0.total_cmp(&b.0));
    let (mut total, mut end) = (0.0, f64::MIN);
    for (a, b) in spans {
        total += (b - a.max(end)).max(0.0);
        end = end.max(b);
    }
    total
}

fn line_of(turn: Turn, session: &str) -> Option<String> {
    let end = turn.responses.values().map(|r| r.1).reduce(f64::max)?;
    let model: Vec<_> = turn.responses.values().copied().collect();
    let first = model.iter().map(|r| r.1).fold(f64::MAX, f64::min) - turn.start;
    let mut batches: HashMap<&str, (usize, f64)> = HashMap::new();
    for call in &turn.calls {
        let batch = batches.entry(&call.response).or_insert((0, call.start));
        *batch = (batch.0 + 1, batch.1.min(call.start));
    }
    let within: Vec<&Call> = turn.calls.iter().filter(|c| c.start < end).collect();
    let span = |c: &&Call| (c.start, c.end.min(end));
    let (asks, tools): (Vec<_>, Vec<_>) = within.iter().partition(|c| ASKS.contains(&c.kind.as_str()));
    let asked = covered(asks.iter().map(span).collect());
    let mut busy = model.clone();
    busy.extend(within.iter().map(span));
    let mut ordered = tools.clone();
    ordered.sort_by(|a, b| a.end.total_cmp(&b.end));
    let mut kinds: BTreeMap<&str, (usize, f64)> = BTreeMap::new();
    let (mut longest, mut done) = (("", 0.0), f64::MIN);
    for call in ordered {
        let took = (span(&call).1 - call.start.max(done)).max(0.0);
        done = done.max(span(&call).1);
        let sum = kinds.entry(&call.kind).or_default();
        *sum = (sum.0 + 1, sum.1 + took);
        if took > longest.1 {
            longest = (&call.kind, took);
        }
    }
    // The longest stretch in which neither a response nor a call was on its way.
    let mut sorted = busy.clone();
    sorted.sort_by(|a, b| a.0.total_cmp(&b.0));
    let (mut idle, mut last) = (0.0, turn.start);
    for (a, b) in sorted {
        idle = f64::max(idle, a - last);
        last = last.max(b);
    }
    let longest = if longest.1 > 0.0 { format!("[\"{}\",{:.1}]", longest.0, longest.1) } else { "null".into() };
    let first_sent = |c: &&&Call| c.light && batches[c.response.as_str()].1 == c.start;
    let quick = |c: &&Call| {
        let or_null = |time: Option<f64>| time.map_or("null".into(), |t| format!("{t:.2}"));
        let whole = Some(c.end - c.start).filter(|_| batches[c.response.as_str()].0 == 1);
        let sandboxed = c.sandboxed.map_or("null".into(), |s| s.to_string());
        format!("[{},{},{sandboxed}]", or_null(whole), or_null(c.began.map(|b| c.end - b)))
    };
    let quick: Vec<_> = tools.iter().filter(first_sent).map(quick).collect();
    let kinds: Vec<_> = kinds.iter().map(|(k, (n, t))| format!("\"{k}\":[{n},{t:.1}]")).collect();
    let back: Vec<_> = turn.back.iter().filter(|at| **at < end).collect();
    let total = end - turn.start - asked;
    (total > 0.0).then(|| {
        format!(
            "{{\"id\":\"{}\",\"session\":\"{session}\",\"at\":\"{}\",\"machine\":\"{}\",\"app\":\"{}\",\"model\":\"{}\",\"effort\":\"{}\",\
             \"total\":{total:.1},\"asked\":{asked:.1},\"modelTime\":{:.1},\"toolTime\":{:.1},\"other\":{:.1},\"idle\":{idle:.1},\"first\":{first:.1},\
             \"responses\":{},\"calls\":{},\"output\":{:.0},\"sentBack\":{},\"sentBackTime\":{:.1},\"longest\":{longest},\"tools\":{{{}}},\"quick\":[{}]}}",
            turn.id, turn.at, if turn.mac { "mac" } else { "linux" }, turn.app, turn.model, turn.effort,
            covered(model), covered(tools.iter().map(|c| span(c)).collect()), end - turn.start - covered(busy),
            turn.responses.len(), tools.len(), turn.output.values().sum::<f64>(), back.len(),
            back.first().map_or(0.0, |at| end - **at), kinds.join(","), quick.join(",")
        )
    })
}

enum Said {
    Prompt,
    Other,
    Nothing,
}

/// Whether a user entry with no tool result is the user's prompt, starts other work or neither.
fn said(entry: &Object, message: &Object) -> Said {
    if entry.is("isMeta") || entry.is("isCompactSummary") {
        return Said::Nothing;
    }
    if entry.object("origin").text("kind") == Some("human") {
        return Said::Prompt;
    }
    let content = message.get("content").unwrap_or("");
    let text = message.text("content").or_else(|| parts(content).first().and_then(|b| Object::new(b).text("text"))).unwrap_or("");
    let named = entry.get("origin").is_some() || entry.get("promptSource").is_some();
    let command = text.starts_with("<command-name>") || text.starts_with("<local-command");
    if !command && (named || text.starts_with("[Request interrupted")) { Said::Other } else { Said::Nothing }
}

fn read(path: &Path) -> Vec<String> {
    let session = path.file_stem().unwrap_or_default().to_string_lossy().into_owned();
    let Ok(file) = File::open(path) else { return Vec::new() };
    let mut lines = BufReader::with_capacity(1 << 20, file);
    let (mut out, mut turn, mut bytes) = (Vec::new(), None::<Turn>, Vec::new());
    let mut written: HashMap<String, f64> = HashMap::new();
    let mut began: HashMap<String, f64> = HashMap::new();
    let mut waiting: HashMap<String, Call> = HashMap::new();
    loop {
        bytes.clear();
        if !matches!(lines.read_until(b'\n', &mut bytes), Ok(n) if n > 0) {
            break;
        }
        let line = String::from_utf8_lossy(&bytes);
        let entry = Object::new(&line);
        let Some((stamp, at)) = entry.text("timestamp").and_then(|t| Some((t, seconds(t)?))) else { continue };
        if let Some(id) = entry.text("uuid") {
            written.insert(id.into(), at);
        }
        // A fork starts with a copy of the session it came from, whose own file covers that part.
        if entry.text("sessionId").is_some_and(|s| s != session) || entry.is("isSidechain") {
            continue;
        }
        let message = entry.object("message");
        match entry.text("type") {
            Some("call-started") => {
                began.extend(entry.text("toolUseId").map(|id| (id.to_string(), at)));
            }
            Some("system") => {
                if let Some(turn) = turn.as_mut().filter(|_| entry.get("hookErrors").is_some_and(|e| e != "[]")) {
                    turn.back.push(at);
                }
            }
            Some("user") => {
                let blocks: Vec<_> = parts(message.get("content").unwrap_or("")).into_iter().map(Object::new).collect();
                let mut results = false;
                for block in blocks.iter().filter(|b| b.text("type") == Some("tool_result")) {
                    results = true;
                    let id = block.text("tool_use_id").unwrap_or("");
                    let Some((call, turn)) = waiting.remove(id).zip(turn.as_mut()) else { continue };
                    let sandboxed = entry.get("sandboxed").map(|s| s == "true");
                    let light = call.light && !block.is("is_error");
                    turn.calls.push(Call { end: at, began: began.remove(id), light, sandboxed, ..call });
                }
                let said = if results { Said::Nothing } else { said(&entry, &message) };
                if matches!(said, Said::Nothing) {
                    continue;
                }
                out.extend(turn.take().and_then(|t| line_of(t, &session)));
                waiting.clear();
                if matches!(said, Said::Prompt) {
                    turn = Some(Turn {
                        id: entry.text("uuid").unwrap_or("").into(),
                        at: stamp.into(),
                        start: at,
                        app: entry.text("entrypoint").unwrap_or("").into(),
                        mac: entry.text("cwd").is_some_and(|c| c.starts_with("/Users")),
                        model: String::new(),
                        effort: String::new(),
                        responses: HashMap::new(),
                        output: HashMap::new(),
                        calls: Vec::new(),
                        back: Vec::new(),
                    });
                }
            }
            Some("assistant") => {
                let Some(turn) = turn.as_mut().filter(|_| message.text("model") != Some("<synthetic>")) else { continue };
                let response = message.text("id").unwrap_or("");
                let sent = entry.text("parentUuid").and_then(|p| written.get(p)).map_or(at, |t| t.min(at));
                let span = turn.responses.entry(response.into()).or_insert((sent.max(turn.start), at));
                span.1 = span.1.max(at);
                turn.output.insert(response.into(), message.object("usage").number("output_tokens"));
                turn.model = message.text("model").unwrap_or("").into();
                if let Some(effort) = entry.text("effort") {
                    turn.effort = effort.into();
                }
                for block in parts(message.get("content").unwrap_or("")).into_iter().map(Object::new) {
                    let Some(id) = block.text("id").filter(|_| block.text("type") == Some("tool_use")) else { continue };
                    let command = block.object("input").text("command").unwrap_or("");
                    let name = block.text("name").unwrap_or("");
                    waiting.insert(id.into(), Call {
                        response: response.into(),
                        start: at,
                        began: None,
                        end: at,
                        kind: kind_of(name, command),
                        light: name == "Bash" && is_light(command),
                        sandboxed: None,
                    });
                }
            }
            _ => {}
        }
    }
    out.extend(turn.and_then(|t| line_of(t, &session)));
    out
}

// The log.

type Log = BTreeMap<(String, String), String>;

fn add(log: &mut Log, line: String) {
    let row = Object::new(&line);
    if let (Some(at), Some(id)) = (row.text("at"), row.text("id")) {
        log.insert((at.into(), id.into()), line);
    }
}

fn update(home: &Path, everything: bool) -> std::io::Result<(Log, usize)> {
    let store = home.join(".claude/dream/reply-times");
    fs::create_dir_all(&store)?;
    let mut log = Log::new();
    for file in fs::read_dir(&store)?.flatten().map(|f| f.path()) {
        // A copy the file sync kept beside a month's file has a longer name.
        if file.extension().is_some_and(|e| e == "jsonl") && file.file_stem().is_some_and(|s| s.len() == 7) {
            fs::read_to_string(&file)?.lines().for_each(|line| add(&mut log, line.into()));
        }
    }
    let newest = log.keys().next_back().and_then(|(at, _)| seconds(at)).filter(|_| !everything);
    let since = newest.map_or(0.0, |at| at - LATE);
    // Some project folders are links to others, so a transcript counts once, by its real path.
    let mut files: HashSet<(u64, PathBuf)> = HashSet::new();
    for file in fs::read_dir(home.join(".claude/projects"))?.flatten().filter_map(|d| fs::read_dir(d.path()).ok()).flatten().flatten() {
        let path = file.path();
        let Some(meta) = fs::metadata(&path).ok().filter(|m| m.is_file() && path.extension().is_some_and(|e| e == "jsonl")) else { continue };
        let changed = meta.modified()?.duration_since(UNIX_EPOCH).unwrap_or_default().as_secs_f64();
        if changed >= since {
            files.insert((meta.len(), path.canonicalize()?));
        }
    }
    let mut files: Vec<_> = files.into_iter().collect();
    files.sort_by(|a, b| b.cmp(a));
    let next = AtomicUsize::new(0);
    let work = || {
        let take = || files.get(next.fetch_add(1, Ordering::Relaxed));
        std::iter::from_fn(take).flat_map(|(_, path)| read(path)).collect::<Vec<_>>()
    };
    let fresh: Vec<String> = std::thread::scope(|s| {
        let threads: Vec<_> = (0..THREADS).map(|_| s.spawn(work)).collect();
        threads.into_iter().flat_map(|t| t.join().expect("a transcript could not be read, so nothing was written")).collect()
    });
    let sessions: HashSet<_> = files.iter().filter_map(|(_, p)| Some(p.file_stem()?.to_string_lossy().into_owned())).collect();
    log.retain(|_, line| !Object::new(line).text("session").is_some_and(|s| sessions.contains(s)));
    fresh.into_iter().for_each(|line| add(&mut log, line));
    let mut months: BTreeMap<&str, String> = BTreeMap::new();
    for ((at, _), line) in &log {
        *months.entry(&at[..7]).or_default() += &format!("{line}\n");
    }
    for (month, text) in months {
        let file = store.join(format!("{month}.jsonl"));
        if fs::read_to_string(&file).ok().as_deref() != Some(&text) {
            fs::write(store.join("new"), text)?;
            fs::rename(store.join("new"), file)?;
        }
    }
    Ok((log, files.len()))
}

// The report.

struct Row<'a> {
    fields: Object<'a>,
    week: i64,
    mac: bool,
    total: f64,
    tools: Vec<(&'a str, f64, f64)>,
    quick: Vec<(Option<f64>, Option<f64>, Option<bool>)>,
}

fn row(line: &str, now: f64) -> Option<Row<'_>> {
    let fields = Object::new(line);
    let pair = |p: &[&'_ str]| -> (f64, f64) {
        let n = parts(p[1]);
        (n[0].parse().unwrap_or(0.0), n[1].parse().unwrap_or(0.0))
    };
    let quick = |q: &str| {
        let q = parts(q);
        (q[0].parse().ok(), q[1].parse().ok(), q[2].parse().ok())
    };
    Some(Row {
        week: ((now - seconds(fields.text("at")?)?) / (7.0 * DAY)).floor() as i64,
        mac: fields.text("machine") == Some("mac"),
        total: fields.number("total"),
        tools: fields.object("tools").0.chunks_exact(2).map(|p| (p[0].trim_matches('"'), pair(p).0, pair(p).1)).collect(),
        quick: parts(fields.get("quick").unwrap_or("")).into_iter().map(quick).collect(),
        fields,
    })
}

fn at_rank(mut values: Vec<f64>, rank: f64) -> Option<f64> {
    values.sort_by(f64::total_cmp);
    let place = rank * (values.len().checked_sub(1)? as f64);
    let (low, high) = (values[place.floor() as usize], values[place.ceil() as usize]);
    Some(low + (high - low) * place.fract())
}

fn median(values: impl Iterator<Item = f64>, digits: usize) -> String {
    at_rank(values.collect(), 0.5).map_or("-".into(), |v| format!("{v:.digits$}"))
}

fn share(part: f64, whole: f64) -> String {
    if whole > 0.0 { format!("{:.0}%", 100.0 * part / whole) } else { "-".into() }
}

fn table(out: &mut String, title: &str, head: &str, rows: Vec<Vec<String>>) {
    if !rows.is_empty() {
        *out += &format!("## {title}\n\n| {head} |\n|{}\n", "-|".repeat(head.split(" | ").count()));
        rows.iter().for_each(|r| *out += &format!("| {} |\n", r.join(" | ")));
        *out += "\n";
    }
}

fn report(log: &Log, read: usize, home: &Path) -> String {
    let out = &mut String::new();
    let now = SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_secs_f64();
    let all: Vec<Row> = log.values().filter_map(|line| row(line, now)).collect();
    let longest = |r: &Row| parts(r.fields.get("longest").unwrap_or("")).get(1).and_then(|s| s.parse::<f64>().ok()).unwrap_or(0.0);
    let (app, elsewhere): (Vec<&Row>, Vec<&Row>) = all.iter().partition(|r| r.fields.text("app") == Some(APP));
    let (held, kept): (Vec<&Row>, Vec<&Row>) = app.iter().partition(|r| longest(r) > LEFT_OUT || r.fields.number("idle") > LEFT_OUT);
    let days = log.keys().next().zip(log.keys().next_back()).map(|(a, b)| format!("{} to {}", &a.0[..10], &b.0[..10]));
    *out += &format!(
        "{} prompts in the log, {}, {read} transcripts read now. The figures below are for the {} typed in the desktop app. Left out: {} typed elsewhere, \
         and {} with a call or a pause over {:.0} minutes, {} of them in the last 7 days.\n\
         Times are medians per prompt in seconds unless a column says otherwise. A week is 7 days counted back from now.\n\n",
        all.len(), days.unwrap_or_default(), kept.len(), elsewhere.len(), held.len(), LEFT_OUT / 60.0, held.iter().filter(|r| r.week == 0).count()
    );
    let mid = |rows: &[&Row], key: &str| median(rows.iter().map(|r| r.fields.number(key)), 0);
    for mac in [true, false] {
        let name = if mac { "mac" } else { "linux" };
        let weeks = |line: &dyn Fn(Vec<&Row>) -> Option<Vec<String>>| -> Vec<Vec<String>> {
            let of = |week: i64| kept.iter().copied().filter(|r| r.mac == mac && r.week == week).collect::<Vec<_>>();
            let named = |week: i64| {
                let mut cells = vec![date(now - (week + 1) as f64 * 7.0 * DAY)];
                cells.extend(line(of(week)).filter(|_| !of(week).is_empty())?);
                Some(cells)
            };
            (0..WEEKS).rev().filter_map(named).collect()
        };
        table(out, &format!("Weeks on {name}"),
            "7 days from | prompts | reply | slowest 10% over | model | tools | other | first output | responses | calls | sent back by a hook",
            weeks(&|r| Some(vec![
                r.len().to_string(), mid(&r, "total"), at_rank(r.iter().map(|r| r.total).collect(), 0.9).map_or("-".into(), |v| format!("{v:.0}")),
                mid(&r, "modelTime"), mid(&r, "toolTime"), mid(&r, "other"), mid(&r, "first"), mid(&r, "responses"), mid(&r, "calls"),
                share(r.iter().filter(|r| r.fields.number("sentBack") > 0.0).count() as f64, r.len() as f64),
            ])));
        table(out, &format!("What one small command costs on {name}, such as a cat"),
            "7 days from | in the sandbox: sent alone, whole call | count | time it ran | count | outside: sent alone, whole call | count | time it ran | count",
            weeks(&|r| {
                let cells = |sandboxed| {
                    let q = || r.iter().flat_map(|r| r.quick.iter()).filter(move |q| q.2.unwrap_or(false) == sandboxed);
                    let (whole, ran) = (q().filter_map(|q| q.0), q().filter_map(|q| q.1));
                    vec![median(whole.clone(), 2), whole.count().to_string(), median(ran.clone(), 2), ran.count().to_string()]
                };
                Some([cells(true), cells(false)].concat())
            }));
    }
    let mut models: BTreeMap<(&str, &str), Vec<&Row>> = BTreeMap::new();
    for r in kept.iter().filter(|r| r.week < 4) {
        models.entry((r.fields.text("model").unwrap_or(""), r.fields.text("effort").unwrap_or(""))).or_default().push(r);
    }
    let sum = |rows: &[&Row], key: &str| rows.iter().map(|r| r.fields.number(key)).sum::<f64>();
    let mut models: Vec<_> = models.into_iter().filter(|(_, r)| r.len() >= 20).collect();
    models.sort_by_key(|(_, r)| std::cmp::Reverse(r.len()));
    table(out, "Models, last 28 days", "model | effort | prompts | reply | responses | model time per response | output tokens per model second | output tokens",
        models.iter().map(|((model, effort), r)| vec![
            model.to_string(), effort.to_string(), r.len().to_string(), mid(r, "total"), mid(r, "responses"),
            format!("{:.1}", sum(r, "modelTime") / sum(r, "responses")), format!("{:.0}", sum(r, "output") / sum(r, "modelTime")), mid(r, "output"),
        ]).collect());
    for mac in [true, false] {
        let of = |weeks: std::ops::RangeInclusive<i64>| kept.iter().copied().filter(|r| r.mac == mac && weeks.contains(&r.week)).collect::<Vec<_>>();
        let sums = |rows: &[&Row]| {
            let mut sums: HashMap<String, (f64, f64)> = HashMap::new();
            for (kind, n, t) in rows.iter().flat_map(|r| r.tools.iter()) {
                let sum = sums.entry(kind.to_string()).or_default();
                *sum = (sum.0 + n, sum.1 + t);
            }
            sums
        };
        let (recent, before) = (of(0..=0), of(1..=4));
        let (now, then) = (sums(&recent), sums(&before));
        let mut top: Vec<_> = now.iter().collect();
        top.sort_by(|a, b| b.1.1.total_cmp(&a.1.1));
        let per = |sum: f64, n: f64| if n > 0.0 { format!("{:.1}", sum / n) } else { "-".into() };
        table(out, &format!("Tools on {}, on average, last 7 days against the 28 before", if mac { "mac" } else { "linux" }),
            "tool | seconds per prompt now | before | calls per prompt now | before | seconds per call now | before",
            top.iter().take(14).map(|(kind, (n, t))| {
                let (m, u) = then.get(*kind).copied().unwrap_or_default();
                let (a, b) = (recent.len() as f64, before.len() as f64);
                vec![kind.to_string(), per(*t, a), per(u, b), per(*n, a), per(m, b), per(*t, *n), per(u, m)]
            }).collect());
    }
    let mut recent: Vec<&Row> = kept.iter().copied().filter(|r| r.week == 0).collect();
    let time = |rows: &[&Row], key: &str| sum(rows, key);
    let long: Vec<_> = recent.iter().copied().filter(|r| r.total > 900.0).collect();
    let back: Vec<_> = recent.iter().copied().filter(|r| r.fields.number("sentBack") > 0.0).collect();
    *out += &format!(
        "Last 7 days: replies over 15 minutes are {} of the prompts and {} of the time. The model took {} of the time, tools {}, which can overlap. \
         After a hook sent a reply back it took {} s more, {} of the time.\n\n",
        share(long.len() as f64, recent.len() as f64), share(time(&long, "total"), time(&recent, "total")), share(time(&recent, "modelTime"), time(&recent, "total")),
        share(time(&recent, "toolTime"), time(&recent, "total")), mid(&back, "sentBackTime"), share(time(&back, "sentBackTime"), time(&recent, "total"))
    );
    let folders = fs::read_dir(home.join(".claude/projects")).map(|d| d.flatten().map(|f| f.path()).collect::<Vec<_>>()).unwrap_or_default();
    recent.sort_by(|a, b| b.total.total_cmp(&a.total));
    table(out, "The 15 slowest replies of the last 7 days", "prompt at | reply | model | tools | other | responses | calls | longest call | transcript",
        recent.iter().take(15).map(|r| {
            let number = |key| format!("{:.0}", r.fields.number(key));
            let name = format!("{}.jsonl", r.fields.text("session").unwrap_or(""));
            let folder = folders.iter().find(|f| !f.is_symlink() && f.join(&name).exists()).and_then(|f| f.file_name());
            let place = folder.map_or(format!("{name}, deleted"), |f| format!("~/.claude/projects/{}/{name}", f.to_string_lossy()));
            let longest = parts(r.fields.get("longest").unwrap_or("")).join(" ").replace('"', "");
            vec![r.fields.text("at").unwrap_or("").into(), format!("{:.0}", r.total), number("modelTime"), number("toolTime"), number("other"),
                number("responses"), number("calls"), longest, place]
        }).collect());
    std::mem::take(out)
}

fn main() -> std::io::Result<()> {
    let given: Vec<String> = std::env::args().skip(1).collect();
    if given.iter().any(|a| a != "--all") {
        eprintln!("usage: reply-times.sh [--all]");
        std::process::exit(2);
    }
    let home = PathBuf::from(std::env::var_os("HOME").expect("HOME is not set"));
    let (log, read) = update(&home, !given.is_empty())?;
    if log.is_empty() {
        eprintln!("reply-times: no prompt with a reply in the {read} transcripts under ~/.claude/projects");
        std::process::exit(1);
    }
    // A reader that stops early, such as head, is no error.
    let _ = std::io::stdout().write_all(report(&log, read, &home).as_bytes());
    Ok(())
}
