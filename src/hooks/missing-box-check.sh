#!/usr/bin/env bash

# Runs every check of ~/.claude/on-demand/missing-box.md in one call, for a
# reply whose next-step box or Cmd+Enter button was missing: the one before the
# session's last prompt, which reports the miss.
#
#   missing-box-check.sh [<session id> [<UTC time>]]
#
# With no id it reads the session it runs in. A time such as 2026-12-22T12:26
# takes the last prompt sent by then instead. It prints what each check read
# and the cause, or "unexplained", and adds that to a log in ~/.claude/archive/,
# one file per system, since two computers can share ~/.claude. The log holds no
# text of the chat.

set -u
fail() { echo "missing-box-check: $1" >&2; exit 1; }
command -v jq >/dev/null 2>&1 || fail "needs jq"
session="${1:-${CLAUDE_CODE_SESSION_ID:-}}"
case "$session" in "" | *[!A-Za-z0-9-]*) fail "give a session id" ;; esac
root="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
app="$HOME/Library/Application Support/Claude"
logs="$HOME/Library/Logs/Claude"
[ -d "$app" ] || { app="$HOME/.config/Claude"; logs="$app/logs"; }

transcript="$(find "$root/projects/" -maxdepth 2 -name "$session*.jsonl" -type f 2>/dev/null | head -n 1)"
[ -n "$transcript" ] || fail "no transcript of $session"
record="$(grep -rl --include='local_*.json' "\"cliSessionId\": *\"$session" "$app/claude-code-sessions" 2>/dev/null | head -n 1)"
box=""
[ -n "$record" ] && box="$(jq -c '.answerBox // {}' "$record" 2>/dev/null)"
failures="$(grep -hF '[AnswerBox]' "$logs"/main*.log 2>/dev/null | tail -n 200)"
window="${CLAUDE_CODE_AUTO_COMPACT_WINDOW:-}"
case "$window" in "" | *[!0-9]*) window=300000 ;; esac

found="$(jq -nRc --arg until "${2:-9}" --arg failures "$failures" --argjson box "${box:-null}" --argjson window "$window" '
  def words: if type == "string" then . else map(select(.type == "text") | .text) | join("\n") end;
  def clock: sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601 | strflocaltime("%Y-%m-%d %H:%M:%S");
  [inputs | fromjson? | select((.type == "user" or .type == "assistant") and (.isSidechain | not))
    | (.message.content // "") as $c
    | {type, uuid, at: (.timestamp // ""), far: (.queueSkipSlashCommands == true), error: (.isApiErrorMessage == true),
       text: ($c | words), usage: (if .message.model == "<synthetic>" then null else .message.usage end),
       typed: (.type == "user" and ((.isMeta or .isCompactSummary) | not)
         and ($c | type == "string" or (map(.type) | index("tool_result") | not))
         and ($c | words | test("^(<task-notification|<local-command|\\[Request interrupted)") | not))}] as $rows
  | [range($rows | length) | select($rows[.].typed and $rows[.].at[0:($until | length)] <= $until)] as $typed
  | select($typed | length > 0)
  | $rows[$typed[-1]] as $report
  | ([range($typed[-1]) | select($rows[.].type == "assistant")] | last // 0) as $end
  | ([$typed[] | select(. < $end)] | last // 0) as $from
  | [$rows[$from:$typed[-1]][] | select(.type == "assistant")] as $reply
  | select($reply | length > 0)
  | ([$reply[] | select(.text != "") | .text] | last // "") as $said
  | ([$said | split("\n")[] | select(test("\\S"))] | last // "" | gsub("^[\\s*_]+|[\\s*_]+$"; "")) as $line
  | ([$reply[].usage | values] | last // {}
      | (.input_tokens // 0) + (.cache_read_input_tokens // 0) + (.cache_creation_input_tokens // 0) + (.output_tokens // 0)) as $tokens
  | (if $box == null then "unread" elif $box.afterUuid == null then "none"
     elif any($reply[]; .uuid == $box.afterUuid) then "stored" else "another" end) as $stored
  | ($box.actions // [] | .[0] // {}) as $first
  | ($reply[-1].at | clock) as $ended
  | any($failures | split("\n")[]; .[0:19] >= $ended and .[0:19] <= ($report.at | clock)) as $failed
  | {at: $report.at, reply: $reply[-1].uuid, line: ($line | length), tokens: $tokens, limit: ($window - 33000),
     answered_far: $rows[$from].far, report_far: $report.far, box: $stored,
     first: (if $stored != "stored" then null elif $first.action then "the action \($first.action)" else "a reply" end),
     failed: $failed,
     cause: (
       if $reply[-1].error then "the turn ended on an error, not normally"
       elif ($line | endswith("?") | not) then "the last line of the reply is no question"
       elif $rows[$from].far then "Remote Control: the prompt it answered came from another device"
       elif $stored == "stored" and $first.action then "the first button is an action of the app, \($first.action)"
       elif $stored == "stored" and $report.far then "unexplained: this computer stored the box, the other device showed no button"
       elif $stored == "stored" then "unexplained: the app stored the box"
       elif ($line | test("archiv\\w* (this|the) session(?![\\w\u0027])"; "i") or test("\\b(this|the) session(?![\\w\u0027]).*archiv"; "i"))
           and $line != "Shall I archive this session now that its handoff is written?"
         then "perhaps the wording: an archive question in other words than next-step-box.md gives"
       elif $tokens >= $window - 36000 then "near the compaction limit: check side-question-no-compact.sh"
       elif $failed then "the side question failed, as main.log says"
       else "unexplained" end)}' "$transcript" 2>/dev/null)"
[ -n "$found" ] || fail "no reply before that prompt in $session"

jq -r '
  def from: if . then "sent from another device" else "sent from this computer" end;
  "prompt that reports the miss: \(.at), \(.report_far | from)",
  "prompt the reply answered: \(.answered_far | from)",
  "last line of the reply: \(.line) characters",
  "tokens: \(.tokens), with compaction from about \(.limit)",
  "box in the record of the app: \({unread: "no record on this computer", none: "none", another: "only one of another reply"}[.box] // "stored, first button \(.first)")",
  "[AnswerBox] line in main.log: \(if .failed then "yes" else "none" end)",
  "cause: \(.cause)"' <<<"$found"

log="$root/archive/next-step-box/missing-box/checks-$(uname -s).jsonl"
grep -qsF "$(jq -r .reply <<<"$found")" "$log" && exit 0
{ mkdir -p "${log%/*}" && jq -c --arg s "$session" '{session: $s} + .' <<<"$found" >>"$log"; } 2>/dev/null ||
  echo "not logged, since this call cannot write $log"
