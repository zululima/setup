#!/usr/bin/env bash

# Claude Code UserPromptSubmit hook for the last day of a month. Toggl can lock
# a month once it is over, and no one knows which prompt of its last day is the
# last one, so each typed prompt of that day has its session keep Toggl right.
# The day's first one starts a whole check. After it the session judges its own
# prompt: work starts a check, anything else leaves Toggl alone. The hook says
# nothing while the last entry in Toggl already reaches past the prompt, on
# other days, without ~/.claude/skills/toggl/month-end.md, which says how to
# check, or away from a Mac, whose logs that check reads.
#
#   toggl-month-end.sh              the hook, with its input on stdin
#   toggl-month-end.sh start        claim the check, or learn that another
#                                   session has it, which then goes on for the
#                                   prompt of the one that asked
#   toggl-month-end.sh prompts      print the prompts typed since the last
#                                   check, or since midnight before the first
#   toggl-month-end.sh done 14:15   the check is finished and the day's last
#                                   entry ends at 14:15; asks for more when a
#                                   prompt past that came meanwhile
#   toggl-month-end.sh drop         the check failed
#
# The state is in ~/.claude/dream/toggl-month-end, where the Bash sandbox lets
# a session write: the time Toggl is right through, the running check and a
# prompt that came during it, all in seconds since 1970. A check older than 15
# minutes counts as stopped. TOGGL_MONTH_END_NOW sets the time in tests.

set -u
command -v jq >/dev/null 2>&1 || exit 0
config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
state="$config/dream/toggl-month-end"
now="${TOGGL_MONTH_END_NOW:-$(date +%s)}"

at() { date -r "$1" "+$2" 2>/dev/null || date -d "@$1" "+$2"; }
today_at() {
  date -j -f '%F %T' "$(at "$now" %F) $1:00" +%s 2>/dev/null || date -d "$(at "$now" %F) $1:00" +%s
}
saved() {
  local value=""
  [ -f "$state/$1" ] && read -r value <"$state/$1"
  case "$value" in "" | *[!0-9]*) echo 0 ;; *) echo "$value" ;; esac
}

# What the user typed, without the reminder the desktop app puts in front of a
# first prompt, and nothing for a prompt that no one typed.
typed='gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "") | gsub("^\\s+|\\s+$"; "")
  | select(. != "" and (contains("## You are a session started from another session") | not)
    and (test("^(<(task-notification|agent-message|cross-session-message|teammate-message|scheduled-task|side-sessions-event|ci-monitor-event)\\b|\\[Cross-session|Background \\(from the session that started this one\\)|Run these prompt files one after another|The app was quit while you were working)") | not))'

case "${1:-}" in
  start)
    mkdir -p "$state" || exit 1
    claimed="$(saved claim)"
    if [ $((now - claimed)) -lt 900 ]; then
      echo "$now" >"$state/pending"
      echo "Another session has checked Toggl since $(at "$claimed" %H:%M) and goes on for this prompt. Leave Toggl to it."
      exit 0
    fi
    echo "$now" >"$state/claim"
    echo 0 >"$state/pending"
    echo "The check is yours for 15 minutes."
    exit 0 ;;
  prompts)
    since="$(saved through)" midnight="$(today_at 00:00)"
    [ "$since" -gt "$midnight" ] || since="$midnight"
    find "$config/prompt-log" -name '*.jsonl' -mtime -2 -exec cat {} + 2>/dev/null |
      jq -R -r --argjson since "$since" "$(printf '%s' 'fromjson?
        | (.timestamp | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601) as $t | select($t >= $since)
        | (.cwd // "" | split("/") | last // "") as $dir | .session_id[0:8] as $id
        | .prompt | ' "$typed" ' | [($t | strflocaltime("%H:%M")), $id, $dir, (.[0:2000] | gsub("\\s+"; " ") | .[0:200])] | @tsv')" | sort
    exit 0 ;;
  done)
    case "${2:-}" in
      [0-2][0-9]:[0-5][0-9]) ;;
      *)
        echo "usage: toggl-month-end.sh done HH:MM, the time the day's last entry ends" >&2
        exit 2 ;;
    esac
    mkdir -p "$state" || exit 1
    claimed="$(saved claim)" pending="$(saved pending)" through="$(today_at "$2")"
    [ "$claimed" -gt 0 ] || claimed="$now"
    [ "$through" -ge "$claimed" ] || through="$claimed"
    echo "$through" >"$state/through"
    if [ "$pending" -ge "$through" ]; then
      echo "$now" >"$state/claim"
      echo 0 >"$state/pending"
      echo "A work prompt came at $(at "$pending" %H:%M) while this check ran. Check the time since $(at "$through" %H:%M) too, then run done again."
      exit 0
    fi
    rm -f "$state/claim" "$state/pending"
    echo "Toggl is right through $(at "$through" %H:%M)."
    exit 0 ;;
  drop)
    rm -f "$state/claim" "$state/pending"
    exit 0 ;;
  "") ;;
  *)
    echo "usage: toggl-month-end.sh [start|prompts|done HH:MM|drop]" >&2
    exit 2 ;;
esac

case "$(at "$now" %m)" in
  04 | 06 | 09 | 11) last=30 ;;
  02)
    year="$(at "$now" %Y)" last=28
    [ $((year % 4)) -eq 0 ] && { [ $((year % 100)) -ne 0 ] || [ $((year % 400)) -eq 0 ]; } && last=29 ;;
  *) last=31 ;;
esac
[ "$(at "$now" %d)" = "$last" ] || exit 0
[ -f "$config/skills/toggl/month-end.md" ] && [ "$(uname)" = Darwin ] || exit 0
case "${CLAUDE_CODE_ENTRYPOINT:-}" in sdk-*) exit 0 ;; esac
[ -n "$(jq -r ".prompt // \"\" | $typed | \"typed\"" 2>/dev/null)" ] || exit 0

through="$(saved through)"
[ "$now" -ge "$through" ] || exit 0
if [ "$through" -gt "$(today_at 00:00)" ]; then
  ask="Toggl is right through $(at "$through" %H:%M), and this prompt came at $(at "$now" %H:%M). If the prompt is work, which work on the Claude setup and its tools is too, read ~/.claude/skills/toggl/month-end.md and follow it before the work the prompt asks for. If it is own time or about a project of the user's own, leave Toggl alone and say nothing of it."
else
  ask="No session has checked today yet. Before the work this prompt asks for, read ~/.claude/skills/toggl/month-end.md and follow it, whatever the prompt is about."
fi
jq -n --arg ask "$ask" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit",
  additionalContext: "Today is the last day of the month, and the user wants Toggl to be right at every prompt of it, since any of them can be their last. \($ask)"}}'
exit 0
