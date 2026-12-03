#!/usr/bin/env bash

# Claude Code hook for UserPromptSubmit, PreToolUse, Stop and SessionEnd. With sleep disabled
# (pmset SleepDisabled 1) a Mac keeps running with the lid shut, but macOS locks the screen as
# the display turns off, and a locked screen keeps clicks and screen captures from reaching apps.
# So while any session works, this keeps the display on with caffeinate, from a prompt or tool
# call until a Stop that leaves no background work, or for 15 minutes with neither. An agent that
# sleeps the display while the lid is shut can read the holder's pid from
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

working() { [ -n "$(find "$dir" -type f -mmin -15 2>/dev/null | head -n 1)" ]; }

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
IFS=$'\t' read -r event session tasks < <(jq -r '[.hook_event_name // "", .session_id // "", (.background_tasks // [] | length)] | @tsv' 2>/dev/null)
case "${session:-}" in "" | *[^A-Za-z0-9_-]*) exit 0 ;; esac
mkdir -p "$dir"
case "${event:-}" in
  Stop)
    if [ "${tasks:-0}" -gt 0 ]; then touch "$dir/$session"; else rm -f "$dir/$session"; fi
    ;;
  SessionEnd) rm -f "$dir/$session" ;;
  UserPromptSubmit | PreToolUse)
    touch "$dir/$session"
    holder_running && exit 0
    pmset -g 2>/dev/null | grep -q 'SleepDisabled[[:space:]]*1' || exit 0
    nohup "$0" hold >/dev/null 2>&1 &
    disown
    ;;
esac
exit 0
