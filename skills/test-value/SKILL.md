---
name: test-value
description: How often a failing test in a Claude Code session caught a real break, per repository and month, from the transcripts, with a model labelling each failure. Load when the user types test-value or asks whether tests catch real bugs or are worth having.
---

# Test value

- `~/.claude/skills/test-value/test-value.py`, run bare, reads every transcript under
  `~/.claude/projects`, pairs each failing test run with the next passing run of the same
  repository in that session, labels the pairs of this machine's sessions that have no label yet,
  and prints a table per repository and one per month. Reading the transcripts takes about a
  minute, and each batch of 8 pairs is one `claude -p` call on Sonnet 5.5 at medium effort, with no
  tools, hooks, MCP servers or saved session.
- The labels: `regression`, an existing test caught a real mistake and the fix changed the code,
  which is the catch the count is for; `stale`, the test expected something outdated or wrong and
  the fix changed the test; `red`, a test written in the session failed before its code existed;
  `noise`, the environment, the command, a hook, tooling or a flaky run failed; `unclear`.
- Each machine labels the pairs of its own sessions only, since the two sign in to different Claude
  accounts and a session's code belongs to the account it ran under. The labels go to
  `~/.claude/test-value/labels.jsonl`, which syncs, so the report on either machine counts both.
- Before a run, read the limits with `get_usage` and `pace.sh` as the `models` skill says. On
  `tight`, run it with `--no-label` and ask in the next-step box before labelling.
- On the CachyOS desktop, a reply gives the rows of its own sessions and the totals of the Mac's,
  as the rule on work topics there says.
- The script reads Claude Code's own transcript format, which can change without notice. A run that
  finds far fewer test runs than the last one means the format moved.
