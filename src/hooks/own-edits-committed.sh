#!/usr/bin/env bash

# Claude Code Stop hook. own-hunks.sh records each edit a session makes to a
# file published from ~/Projects/setup in .git/own-hunks/<session>, and
# sync.sh --commit drops the records of the files it commits. So a file the
# session's records name that is still as its last recorded edit left it, and
# differs from HEAD, holds an edit the session never committed. The turn goes
# back once per set of such paths, to commit and push them or put them back,
# as the mirror skill's rule on committing in the same turn asks. A file that
# another session changed since is left to that session. One that a subagent
# edited last is left to it while it runs, and while a workflow runs, since the
# input does not name a workflow's agents. The first Stop after that checks it.

set -u

config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
checkout="$HOME/Projects/setup"
command -v jq >/dev/null 2>&1 || exit 0
command -v git >/dev/null 2>&1 || exit 0
input="$(cat 2>/dev/null)"
session="$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null)"
case "$session" in "" | *[!A-Za-z0-9_-]*) exit 0 ;; esac
records="$checkout/.git/own-hunks/$session"
sync="$checkout/src/sync.sh"
[ -f "$sync" ] || sync="$checkout/sync.sh"
[ -s "$records" ] && [ -f "$sync" ] || exit 0

running="$(printf '%s' "$input" | jq -r '.background_tasks // [] | .[] | if ((.type // "") | test("workflow")) then "workflow" else .id // empty end' 2>/dev/null)"
helpers="$checkout/.git/own-hunks/agents/$session"

# Succeeds when a helper that still runs made the edit that left path $2 as
# blob $1.
helper_runs() {
  [ -n "$running" ] && [ -f "$helpers" ] || return 1
  local agent
  agent="$(awk -v after="$1" -v p="$2" '{ path = $0; sub(/^[^ ]+ [^ ]+ /, "", path) } path == p { last = $1; id = $2 } END { if (last == after) print id }' "$helpers")"
  [ -n "$agent" ] && printf '%s\n' "$running" | grep -qxF -e "$agent" -e workflow
}

mirrored="$(awk '/^mirrored=\(/ { on = 1; next } on && /^\)/ { exit } on { print $1 }' "$sync")"
left=()
while IFS=' ' read -r after path; do
  [ -n "$path" ] || continue
  if printf '%s\n' "$mirrored" | grep -qxF -- "$path"; then
    file="$config/$path"
  elif [ -f "$checkout/src/$path" ]; then
    file="$checkout/src/$path"
  else
    file="$checkout/$path"
  fi
  [ -f "$file" ] || continue
  now="$(git -C "$checkout" hash-object --no-filters -- "$file" 2>/dev/null)" || continue
  [ "$now" = "$after" ] || continue
  [ "$now" = "$(git -C "$checkout" rev-parse -q --verify "HEAD:src/$path" 2>/dev/null || git -C "$checkout" rev-parse -q --verify "HEAD:$path" 2>/dev/null)" ] && continue
  helper_runs "$after" "$path" && continue
  left+=("$path")
done < <(awk '{
  p = $0; sub(/^[^ ]+ [^ ]+ /, "", p)
  if (!(p in last)) order[++n] = p
  last[p] = $2
} END { for (i = 1; i <= n; i++) print last[order[i]] " " order[i] }' "$records")
[ "${#left[@]}" -gt 0 ] || exit 0

cache="$HOME/Library/Caches"
[ -d "$cache" ] || cache="${XDG_CACHE_HOME:-$HOME/.cache}"
state_dir="${OWN_EDITS_STATE_DIR:-$cache/claude-own-edits-committed}"
mkdir -p "$state_dir" 2>/dev/null || exit 0
find "$state_dir" -type f -mtime +14 -exec rm -f {} + 2>/dev/null
state="$state_dir/$session"
set_of="$(printf '%s\n' "${left[@]}" | LC_ALL=C sort | tr '\n' ' ')"
grep -qxF -- "$set_of" "$state" 2>/dev/null && exit 0
printf '%s\n' "$set_of" >>"$state"

list="$(printf '%s\n' "${left[@]}" | paste -sd ' ' -)"
named="$(printf '%s\n' "${left[@]}" | paste -sd , - | sed 's/,/, /g')"
jq -n --arg r "This turn leaves edits this session made to files published from ~/Projects/setup uncommitted: $named. Load the mirror and commit-messages skills, then commit and push them in this turn with ~/Projects/setup/src/sync.sh --commit <message file> $list, run as a command of its own. If the edit waits for the user's go or the user declined it, put it back instead, and say which in the reply." \
  '{decision: "block", reason: $r}'
