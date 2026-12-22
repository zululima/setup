#!/usr/bin/env bash

# Claude Code PreToolUse hook for the Claude in Chrome tools that open, load or
# close a tab, alone or inside browser_batch. It refuses the call while Chrome
# holds the camera or the microphone, as it does in a call such as Google Meet,
# since a tab can take the call's place on the screen. macOS logs the apps that
# hold either at each change, so the latest line counts, however old it is. A
# hook runs outside the Bash tool's sandbox, in which macOS's log command
# refuses to start. A line from before the log query comes from the copies an
# hourly job may keep in ~/.claude/mic-log, a file per day and the time of the
# last copy in .last, and with no copy of the last 4 hours the query covers
# those hours. A check that finds no call holds for a minute, so a run of steps
# reads the log once. When the log cannot be read, the tab call goes through
# and the session is told that nothing was checked. A system with no log
# command, such as Linux, is let through.

set -u

command -v jq >/dev/null 2>&1 && command -v log >/dev/null 2>&1 || exit 0
jq -e '
  def tab: (.name | sub("^mcp__claude-in-chrome__"; "")
      | IN("navigate", "tabs_create_mcp", "tabs_close_mcp"))
    or .input.createIfEmpty == true;
  ({name: (.tool_name // ""), input: .tool_input} | tab)
    or any(.tool_input.actions[]? | {name: (.name // ""), input}; tab)
' >/dev/null 2>&1 || exit 0

now=$(date +%s)
stamp="${TMPDIR:-/tmp}/claude-no-call-in-chrome"
seen=$(cat "$stamp" 2>/dev/null)
[[ $seen =~ ^[0-9]+$ ]] && ((now - seen < 60)) && exit 0

copies="$HOME/.claude/mic-log"
from=$((now - 14400))
copied=$(cat "$copies/.last" 2>/dev/null)
if [[ $copied =~ ^[0-9]+$ ]] && ((copied - 300 > from)); then
  from=$((copied - 300))
else
  copies=""
fi
lines=$(log show --style compact --start "@$from" --predicate 'process == "ControlCenter"
  AND eventMessage BEGINSWITH "Active activity attributions changed to "' 2>/dev/null)

if [[ $lines != Timestamp* ]]; then
  jq -n --arg note "~/.claude/hooks/no-tab-during-call.sh could not read macOS's log, so \
nothing checked whether the user is in a call in Chrome. Say so in the reply." \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", additionalContext: $note}}'
  exit 0
fi

latest=$(printf '%s\n' "$lines" | grep -F 'changed to [' | tail -1)
[ -z "$latest" ] && [ -n "$copies" ] && latest=$(cat "$copies"/20*.log 2>/dev/null | tail -1)

case "$latest" in
  *'"cam:com.google.Chrome"'* | *'"mic:com.google.Chrome"'*) ;;
  *) echo "$now" >"$stamp"; exit 0 ;;
esac

reason="Chrome holds the camera or the microphone, so the user is in a call there, and a tab \
opened, loaded or closed now can take the call's place on their screen. Do the work that needs \
no tab first, then make this call again. When the call is still on by then, name the step in the \
reply as waiting for it to end. When a page this session opened holds them, such as a Teams join \
form, and the user is in no call, turn its camera and microphone off on that page, and when that \
does not free them, ask the user to close that tab."

jq -n --arg reason "$reason" '{hookSpecificOutput: {hookEventName: "PreToolUse",
  permissionDecision: "deny", permissionDecisionReason: $reason}}'
