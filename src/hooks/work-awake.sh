#!/usr/bin/env bash

# Claude Code hook for UserPromptSubmit, PreToolUse, Stop and SessionEnd. With sleep disabled
# (pmset SleepDisabled 1) a Mac keeps running with the lid shut, but macOS locks the screen as
# the display turns off, and a locked screen keeps clicks and screen captures from reaching apps.
# So while any session works, this keeps the display on with caffeinate, from a prompt or tool
# call until a Stop that leaves no background work, or until 15 minutes pass with no prompt, answer
# or tool result in the session's transcript or its agents' transcripts. Nothing else counts, since
# the session-usage mod works in idle sessions too: its tool calls fire PreToolUse, and each title
# it changes adds lines to the transcript.
# An agent that sleeps the display while the lid is shut can read the holder's pid from
# ~/Library/Caches/local.claude.work-awake.pid and leave the display on, dimmed.

set -u
[ "$(uname)" = Darwin ] || exit 0
dir="$HOME/Library/Caches/local.claude.work-awake"
pidfile="$dir.pid"

holder_running() {
  local pid
  pid="$(cat "$pidfile" 2>/dev/null)" || return 1
  case "$(ps -o command= -p "$pid" 2>/dev/null)" in *work-awake.sh\ hold*) return 0 ;; esac
  return 1
}

# Reads a transcript from its end, since a long session's passes 100 MB.
if command -v tac >/dev/null 2>&1; then backwards=(tac); else backwards=(tail -r); fi
last_active() {
  "${backwards[@]}" "$1" 2>/dev/null | grep -m 1 -E '"type":"(user|assistant)"' |
    grep -oE '"timestamp":"[0-9T:.-]+Z"' | cut -d '"' -f 4 | sort | tail -n 1
}

working() {
  local m t f since
  since="$(date -u -v-15M +%Y-%m-%dT%H:%M:%S 2>/dev/null || date -u -d '15 minutes ago' +%Y-%m-%dT%H:%M:%S)"
  for m in "$dir"/*; do
    t="$(cat "$m" 2>/dev/null)"
    [ -n "$t" ] || continue
    while IFS= read -r f; do
      [[ "$(last_active "$f")" > "$since" ]] && return 0
    done < <(find "$t" "${t%.jsonl}" -name '*.jsonl' -mmin -15 2>/dev/null)
  done
  return 1
}

if [ "${1:-}" = hold ]; then
  holder_running && exit 0
  echo $$ >"$pidfile"
  trap '[ "$(cat "$pidfile" 2>/dev/null)" = $$ ] && rm -f "$pidfile"' EXIT
  caffeinate -d -w $$ &
  idle=0
  while [ "$idle" -lt 2 ]; do
    sleep 20
    if working; then idle=0; else idle=$((idle + 1)); fi
  done
  exit 0
fi

command -v jq >/dev/null 2>&1 || exit 0
IFS=$'\t' read -r event session tasks transcript < <(jq -r '[.hook_event_name // "", .session_id // "", (.background_tasks // [] | length), .transcript_path // ""] | @tsv' 2>/dev/null)
case "${session:-}" in "" | *[^A-Za-z0-9_-]*) exit 0 ;; esac
mkdir -p "$dir"
case "${event:-}" in
  Stop)
    if [ "${tasks:-0}" -gt 0 ]; then echo "$transcript" >"$dir/$session"; else rm -f "$dir/$session"; fi
    ;;
  SessionEnd) rm -f "$dir/$session" ;;
  UserPromptSubmit | PreToolUse)
    echo "$transcript" >"$dir/$session"
    holder_running && exit 0
    pmset -g 2>/dev/null | grep -q 'SleepDisabled[[:space:]]*1' || exit 0
    nohup "$0" hold >/dev/null 2>&1 &
    disown
    ;;
esac
exit 0
