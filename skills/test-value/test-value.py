#!/usr/bin/env python3
"""How often a failing test run in a Claude Code session caught a real break.

Reads every transcript under ~/.claude/projects, pairs each failing test run with the next passing
run of the same repository in that session, has a model label the pairs this machine's sessions
made, and prints a report per repository and per month. Labels go to ~/.claude/test-value/, which
both machines share.

  test-value.py             extract, label this machine's new pairs, report
  test-value.py --no-label  extract and report, no model calls
  test-value.py --batches DIR   write this machine's new pairs for subagents to label
  test-value.py --merge DIR     add the labels the subagents wrote, then report
"""

import argparse
import collections
import glob
import json
import os
import platform
import re
import subprocess
import sys
import tempfile

HOME = os.path.expanduser("~")
STORE = os.path.join(HOME, ".claude", "test-value")
LABELS = os.path.join(STORE, "labels.jsonl")
MODEL, EFFORT, BATCH = "sonnet", "medium", 8
LABEL_NAMES = ["regression", "stale", "red", "noise", "unclear"]

RUN = re.compile(r"\b(pytest|unittest|vitest|jest|phpunit|playwright test|go test|cargo test|"
                 r"(npm|pnpm|yarn|bun) (run )?test\S*|make (check|test)|gradlew\S* \S*[tT]est\S*|"
                 r"just test|evals\.mjs|checks\.mjs|bats)\b")
NOT_RUN = re.compile(r"^\s*(grep|rg|cat|sed|head|tail|ls|find|git|echo|wc|less)\b")
FAILED = re.compile(r"\bFAILED\b|\b[1-9]\d* (failed|failing|errors?)\b|^FAIL\b|Exit code [1-9]", re.M)
TESTFILE = re.compile(r"(^|/)(tests?|__tests__|spec|e2e|playwright)(/|$)|[._-](test|spec)s?\.\w+$|(^|/)test_[^/]+$")
WRITES = re.compile(r"\bsed\s+(-\w+\s+)*-i|\bperl\s+-\w*i|write_text\(|\.write\(|open\([^)]*['\"][wa]b?\+?['\"]|"
                    r"\bcat\s*>|\btee\b|\b(cp|mv|patch)\s|\bgit\s+(restore|checkout|stash|apply|revert|reset)\b")
PATH = re.compile(r"[\w.~/@+-]+\.\w+")
CD = re.compile(r"^\(?\s*cd\s+([^\s&;|)]+)\s*&&")

SYSTEM = """You label failing test runs from Claude Code sessions. Each case gives the failing test
command and the end of its output, test files edited earlier in the session, the edits and commands
made before the next passing run, and that passing command. Edits include Bash commands that write
files, and a command may change files itself before its tests run. Give each case one label:
- regression: an existing test caught a real mistake in code changed in the session, and the fix
  changed that code rather than what the test expects.
- stale: what the test expected was outdated or wrong, or the behaviour changed on purpose, so the
  fix changed the test.
- red: the test was written or extended in this session and failed because the code it checks did
  not exist or was not finished yet.
- noise: the failure came from the environment, the command, setup, tooling, a timeout or a flaky
  run, not from the code under test.
- unclear: the case does not show which.
Give a reason of at most 20 words for each. Answer with the JSON the schema asks for, one entry per
case id."""

SCHEMA = {"type": "object", "required": ["labels"], "properties": {"labels": {"type": "array", "items": {
    "type": "object", "required": ["id", "label", "reason"], "properties": {
        "id": {"type": "string"}, "label": {"enum": LABEL_NAMES}, "reason": {"type": "string"}}}}}}


def this_machine():
    return "mac" if platform.system() == "Darwin" else "linux"


def machine_of(cwd):
    return "mac" if cwd.startswith("/Users/") else "linux"


def repo_of(cwd):
    cwd = cwd.split("/.claude/worktrees/")[0]
    parts = [p for p in re.sub(r"^/(Users|home)/[^/]+/?", "", cwd).split("/") if p]
    if len(parts) >= 2 and parts[0] in ("Projects", "src", "code"):
        return parts[1]
    return parts[-1] if parts else "~"


def clip(text, n):
    text = text if isinstance(text, str) else json.dumps(text)
    return text if len(text) <= n else text[: n // 3] + "\n[...]\n" + text[-(2 * n // 3):]


def transcripts():
    by_name = {}
    for p in sorted(glob.glob(os.path.join(HOME, ".claude", "projects", "*", "*.jsonl")), key=os.path.getsize):
        by_name[os.path.basename(p)] = p
    return sorted(by_name.values())


def read_events(path):
    out = []
    try:
        with open(path, errors="replace") as f:
            for line in f:
                try:
                    out.append(json.loads(line))
                except ValueError:
                    pass
    except OSError:
        pass
    return out


def extract():
    """Every test run, and each failure paired with the next pass of the same repository."""
    runs, pairs = [], []
    for path in transcripts():
        session = os.path.basename(path)[:-6]
        events = read_events(path)
        results = {}
        for e in events:
            for b in (e.get("message") or {}).get("content") or []:
                if isinstance(b, dict) and b.get("type") == "tool_result":
                    results[b.get("tool_use_id")] = (bool(b.get("is_error")), clip(b.get("content") or "", 4000))
        open_pairs, edited, seen = {}, [], set()
        for e in events:
            cwd, ts = e.get("cwd") or "", (e.get("timestamp") or "")[:19]
            for b in (e.get("message") or {}).get("content") or []:
                # a session resumed on the other machine logs its earlier tool calls again under that cwd
                if not (isinstance(b, dict) and b.get("type") == "tool_use") or b.get("id") in seen:
                    continue
                seen.add(b.get("id"))
                name, inp = b.get("name"), b.get("input") or {}
                if name in ("Edit", "Write", "MultiEdit", "NotebookEdit"):
                    fp = inp.get("file_path") or inp.get("notebook_path") or ""
                    edited.append(fp)
                    for pr in open_pairs.values():
                        if name == "Write":
                            pr["edits"].append(f"wrote {fp} ({len((inp.get('content') or '').splitlines())} lines)")
                        else:
                            pr["edits"].append(f"edited {fp}:\n- {clip(inp.get('old_string', ''), 300)}\n"
                                               f"+ {clip(inp.get('new_string', ''), 300)}")
                    continue
                if name != "Bash":
                    continue
                cmd = inp.get("command") or ""
                is_run = bool(RUN.search(cmd)) and not NOT_RUN.match(cmd)
                if not is_run:
                    writes = bool(WRITES.search(cmd))
                    if writes:
                        edited.extend(PATH.findall(cmd))
                    for pr in open_pairs.values():
                        if writes:
                            pr["edits"].append(f"ran in Bash:\n{clip(cmd, 600)}")
                        elif len(pr["commands"]) < 15:
                            pr["commands"].append(clip(cmd, 200))
                    continue
                m = CD.match(cmd)
                where = os.path.expanduser(m.group(1)) if m and m.group(1).startswith(("/", "~")) else cwd
                repo, machine = repo_of(where), machine_of(cwd or where)
                err, out = results.get(b.get("id"), (False, ""))
                failed = err or bool(FAILED.search(out))
                runs.append({"repo": repo, "machine": machine, "month": ts[:7], "failed": failed})
                pr = open_pairs.get(repo)
                if failed and pr is None:
                    open_pairs[repo] = {
                        "id": f"{session}:{b.get('id')}", "repo": repo, "machine": machine, "time": ts,
                        "fail_command": clip(cmd, 1500), "fail_output": clip(out, 2500), "last_output": "",
                        "tests_edited_before": sorted({f for f in edited if TESTFILE.search(f)})[-10:],
                        "edits": [], "commands": []}
                elif failed:
                    pr["last_output"] = clip(out, 1200)
                elif pr is not None:
                    pr["pass_command"] = clip(cmd, 800)
                    pairs.append(open_pairs.pop(repo))
        for pr in open_pairs.values():
            pr["unresolved"] = True
            pairs.append(pr)
    return runs, pairs


def load_labels():
    labels = {}
    try:
        with open(LABELS) as f:
            for line in f:
                try:
                    r = json.loads(line)
                    labels[r["id"]] = r
                except (ValueError, KeyError):
                    pass
    except OSError:
        pass
    return labels


def case_text(pr):
    edits = "\n".join(pr["edits"][:20]) or "(no Edit or Write call, no Bash command that writes files)"
    cmds = "\n".join(pr["commands"]) or "(none)"
    return (f"## case {pr['id']}\nrepository: {pr['repo']}\nfailing command: {pr['fail_command']}\n"
            f"failing output:\n{pr['fail_output']}\n"
            + (f"output of a later failing run:\n{pr['last_output']}\n" if pr["last_output"] else "")
            + f"test files edited earlier in the session, Bash included: {', '.join(pr['tests_edited_before']) or 'none'}\n"
            f"edits before the next pass:\n{edits}\ncommands before the next pass:\n{cmds}\n"
            f"passing command: {pr['pass_command']}\n")


def claude_env():
    keep = ("HOME", "PATH", "USER", "LOGNAME", "LANG", "LC_ALL", "TERM", "SHELL", "TMPDIR", "XDG_RUNTIME_DIR")
    return {k: v for k, v in os.environ.items() if k in keep}


def label_batch(batch):
    prompt = "Label these cases.\n\n" + "\n".join(case_text(pr) for pr in batch)
    with tempfile.TemporaryDirectory() as empty:
        p = subprocess.run(
            ["claude", "-p", "--model", MODEL, "--effort", EFFORT, "--tools", "", "--no-session-persistence",
             "--setting-sources", "project", "--strict-mcp-config", "--disable-slash-commands",
             "--system-prompt", SYSTEM, "--output-format", "json", "--json-schema", json.dumps(SCHEMA)],
            input=prompt, capture_output=True, text=True, cwd=empty, env=claude_env(), timeout=600)
    if p.returncode:
        try:
            why = json.loads(p.stdout).get("result")
        except ValueError:
            why = None
        raise RuntimeError(f"claude -p failed: {(why or p.stderr or p.stdout).strip()[:500]}")
    out = json.loads(p.stdout)
    got = out.get("structured_output") or json.loads(out.get("result") or "{}")
    return got.get("labels", []), out


def unlabelled(pairs, limit=10**6):
    labels = load_labels()
    return [pr for pr in pairs if not pr.get("unresolved") and pr["machine"] == this_machine()
            and pr["id"] not in labels][:limit]


def add_labels(got, ids):
    os.makedirs(STORE, exist_ok=True)
    done = 0
    with open(LABELS, "a") as f:
        for r in got:
            if r.get("id") in ids and r.get("label") in LABEL_NAMES:
                f.write(json.dumps({"id": r["id"], "label": r["label"], "reason": r.get("reason", ""),
                                    "model": MODEL, "effort": EFFORT}) + "\n")
                done += 1
    return done


def label(pairs, limit):
    todo = unlabelled(pairs, limit)
    done = 0
    for i in range(0, len(todo), BATCH):
        batch = todo[i:i + BATCH]
        try:
            got, _ = label_batch(batch)
        except (RuntimeError, subprocess.SubprocessError, ValueError) as e:
            print(f"labelling stopped: {e}\nSKILL.md says how to label through subagents with --batches.",
                  file=sys.stderr)
            break
        done += add_labels(got, {pr["id"] for pr in batch})
        print(f"labelled {done} of {len(todo)}", file=sys.stderr)
    return len(todo)


def write_batches(pairs, out, size=16):
    todo = unlabelled(pairs)
    os.makedirs(os.path.join(out, "results"), exist_ok=True)
    ids = {}
    for n, i in enumerate(range(0, len(todo), size), 1):
        name, batch = f"batch-{n:02d}", todo[i:i + size]
        with open(os.path.join(out, name + ".md"), "w") as f:
            f.write("Label these cases.\n\n" + "\n".join(case_text(pr) for pr in batch))
        ids[name] = [pr["id"] for pr in batch]
    with open(os.path.join(out, "ids.json"), "w") as f:
        json.dump(ids, f, indent=1)
    with open(os.path.join(out, "instructions.txt"), "w") as f:
        f.write(SYSTEM + "\nWrite the answer for batch-NN.md to results/batch-NN.json as\n"
                '{"labels": [{"id": "<case id>", "label": "<label>", "reason": "<reason>"}]}\n')
    print(f"{len(todo)} cases in {len(ids)} batches in {out}")


def merge_batches(out):
    with open(os.path.join(out, "ids.json")) as f:
        ids = json.load(f)
    labels, added = load_labels(), 0
    for name, want in sorted(ids.items()):
        try:
            with open(os.path.join(out, "results", name + ".json")) as f:
                got = json.load(f).get("labels", [])
        except (OSError, ValueError) as e:
            print(f"{name}: {e}", file=sys.stderr)
            continue
        added += add_labels([r for r in got if r.get("id") not in labels], set(want))
        missing = set(want) - {r.get("id") for r in got if r.get("label") in LABEL_NAMES}
        if missing:
            print(f"{name}: no valid label for {len(missing)} of {len(want)} cases", file=sys.stderr)
    print(f"added {added} labels", file=sys.stderr)


def report(runs, pairs):
    labels = load_labels()
    rows = collections.defaultdict(lambda: collections.Counter())
    for r in runs:
        c = rows[(r["machine"], r["repo"])]
        c["runs"] += 1
        c["failed"] += r["failed"]
    months = collections.defaultdict(collections.Counter)
    for pr in pairs:
        c = rows[(pr["machine"], pr["repo"])]
        if pr.get("unresolved"):
            c["unresolved"] += 1
            continue
        lab = labels.get(pr["id"], {}).get("label", "unlabelled")
        c[lab] += 1
        months[pr["time"][:7]][lab] += 1
    cols = ["runs", "failed", "regression", "stale", "red", "noise", "unclear", "unlabelled", "unresolved"]
    lines = ["| machine | repository | " + " | ".join(cols) + " |", "|---|---|" + "---|" * len(cols)]
    for (machine, repo), c in sorted(rows.items(), key=lambda kv: (kv[0][0], -kv[1]["runs"])):
        lines.append(f"| {machine} | {repo} | " + " | ".join(str(c[k]) for k in cols) + " |")
    total = collections.Counter()
    for c in rows.values():
        total.update(c)
    lines.append("| all | all | " + " | ".join(str(total[k]) for k in cols) + " |")
    lines += ["", "| month | " + " | ".join(cols[2:8]) + " |", "|---|" + "---|" * 6]
    for m in sorted(months):
        lines.append(f"| {m} | " + " | ".join(str(months[m][k]) for k in cols[2:8]) + " |")
    print("\n".join(lines))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--no-label", action="store_true", help="make no model calls")
    ap.add_argument("--limit", type=int, default=10**6, help=argparse.SUPPRESS)
    ap.add_argument("--dump", metavar="ID", help=argparse.SUPPRESS)
    ap.add_argument("--batches", metavar="DIR", help="write this machine's new pairs for subagents to label")
    ap.add_argument("--merge", metavar="DIR", help="add the labels subagents wrote under DIR/results")
    args = ap.parse_args()
    runs, pairs = extract()
    if args.dump:
        print(next(case_text(pr) for pr in pairs if pr["id"] == args.dump))
        return
    if args.batches:
        write_batches(pairs, args.batches)
        return
    if args.merge:
        merge_batches(args.merge)
    elif not args.no_label:
        label(pairs, args.limit)
    report(runs, pairs)


if __name__ == "__main__":
    main()
