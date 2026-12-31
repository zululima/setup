#!/usr/bin/env bash
# How long Claude Code took to answer each prompt, on every machine whose transcripts are here.
#   reply-times.sh         reads the transcripts changed since the last run, adds each prompt's times
#                          to ~/.claude/dream/reply-times/<YYYY-MM>.jsonl and prints a report on it
#   reply-times.sh --all   reads every transcript kept again, for a change in what it measures
# The dream workflow runs it once a week. The work is done by reply-times.rs beside this file, which
# a run builds first when its source has changed. Building it needs rustc and no network.
set -eu
src=$(cd "$(dirname "$0")" && pwd)/reply-times.rs
cache=~/.cache/claude-dream
program=$cache/reply-times
# Homebrew's rustup puts rustc on no PATH.
export PATH="$PATH:/opt/homebrew/opt/rustup/bin:/usr/local/opt/rustup/bin:$HOME/.cargo/bin"
if ! cmp -s "$src" "$program.rs" || [ ! -x "$program" ]; then
  mkdir -p "$cache"
  # The linker warns inside the command sandbox of a build that works, so only a failure is shown.
  said=$(rustc --edition 2024 -O -o "$program.new" "$src" 2>&1) || { printf '%s\n' "$said" >&2; exit 1; }
  mv "$program.new" "$program"
  cp "$src" "$program.rs"
fi
exec "$program" "$@"
