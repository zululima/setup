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
# The app settles at a session's first start whether it may have a box, and never for one started over Remote Control.
barred=false
[ -n "$record" ] && jq -e '.remoteControlSpawn != null and .promptAppendSnapshot.toolSets.turnBox == false' "$record" >/dev/null 2>&1 && barred=true
# Nor does one that began in a terminal and was moved into the app, with /desktop or from the app's own list.
moved=false
[ -n "$record" ] && jq -e '.adoptedFromOtherSurface == true and .promptAppendSnapshot.toolSets.turnBox == false' "$record" >/dev/null 2>&1 && moved=true
# A session another one started takes over from it that it gets no box.
inherited=false
[ -n "$record" ] && jq -e '.spawnedFrom != null and .promptAppendSnapshot.toolSets.turnBox == false' "$record" >/dev/null 2>&1 && inherited=true
failures="$(grep -hF '[AnswerBox]' "$logs"/main*.log 2>/dev/null | tail -n 200)"
window="${CLAUDE_CODE_AUTO_COMPACT_WINDOW:-}"
case "$window" in "" | *[!0-9]*) window=300000 ;; esac
# Claude Code records each side question of the app, a "sent" row and a "came" row that names it.
calls="${transcript%.jsonl}/subagents/model-calls/calls.jsonl.record"
asks=""
[ -r "$calls" ] && asks="$(jq -nRc '
  def clock: capture("^(?<s>[^.]+)(?<ms>\\.[0-9]+)?Z$") | (.s + "Z" | fromdateiso8601) + ("0" + (.ms // ".0") | tonumber);
  [inputs | fromjson? | select(.attachment.source? == "app_side_question")] as $rows
  | (reduce ($rows[] | select(.attachment.came)) as $r ({}; .[$r.parentUuid // ""] = $r)) as $came
  | [$rows[] | select(.attachment.sent) | $came[.uuid // ""] as $end
      | {at: .timestamp, answered: ($end.attachment.came.isAnswered == true),
         waited: (if $end then ($end.timestamp | clock) - (.timestamp | clock) | . * 10 | round / 10 else null end)}]' "$calls" 2>/dev/null)"

found="$(jq -nRc --arg until "${2:-9}" --arg failures "$failures" --argjson box "${box:-null}" --argjson asks "${asks:-null}" --argjson window "$window" --argjson barred "$barred" --argjson moved "$moved" --argjson inherited "$inherited" '
  def words: if type == "string" then . else map(select(.type == "text") | .text) | join("\n") end;
  def clock: sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601 | strflocaltime("%Y-%m-%d %H:%M:%S");
  # Claude Code adds "No response requested." as it takes a chat up again, which is no reply of a turn.
  [inputs | fromjson? | select((.type == "user" or .type == "assistant") and (.isSidechain | not))
    | select(.message.model? != "<synthetic>" or .isApiErrorMessage == true)
    | (.message.content // "") as $c
    | {type, uuid, at: (.timestamp // ""), far: (.queueSkipSlashCommands == true), error: (.isApiErrorMessage == true),
       text: ($c | words), usage: (if .message.model == "<synthetic>" then null else .message.usage end),
       origin: (.origin // {} | {kind, name, from}), result: ($c | type == "array" and any(.[]; .type == "tool_result")),
       command: (if .type == "user" and .origin.kind? == "plugin" and (.isMeta | not)
         then ($c | words | capture("<command-name>(?<name>/[^<\\s]+)").name) // null else null end),
       pushed: (.type == "user" and .origin.kind? == "plugin" and ((.isMeta or .isCompactSummary) | not)
         and ($c | words | test("<command-name>|<local-command") | not)),
       typed: (.type == "user" and ((.isMeta or .isCompactSummary) | not) and (.origin.kind? // "human") == "human"
         and (.turnOrigin // "" | . != "host_synthetic" and . != "auto_continuation")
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
  | ($stored == "stored" and ($box.ask // "") == "" and ($box.actions // [] | length) == 0) as $bare
  | ($reply[-1].at | clock) as $ended
  | any($failures | split("\n")[]; .[0:19] >= $ended and .[0:19] <= ($report.at | clock)) as $failed
  | ([$rows[$from:$end][] | select(.command)] | last) as $command
  | ([$rows[$from:$end][] | select(.pushed)] | last) as $pushed
  | ([$rows[$from:$end][].origin | select(.kind == "peer") | .from // "" | select(startswith("local_"))] | last) as $peer
  | ([$rows[$end + 1:][] | select(.type == "user" and (.result | not))] | .[0].at // "") as $next
  | ($next != "" and ($next | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601) - ($reply[-1].at | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601) <= 15) as $waiting
  | (if $asks == null then "unread" else [$asks[] | select(.at >= $reply[-1].at and .at <= $report.at)]
      | if length == 0 then "never" elif any(.[]; .answered) then "answered" else "dropped" end end) as $asked
  | (if $asked == "dropped" then [$asks[] | select(.at >= $reply[-1].at and .at <= $report.at)] | last.waited else null end) as $waited
  | {at: $report.at, reply: $reply[-1].uuid, line: ($line | length), tokens: $tokens, limit: ($window - 33000),
     answered_far: $rows[$from].far, report_far: $report.far, box: $stored,
     first: (if $stored != "stored" then null elif $bare then "none" elif $first.action then "the action \($first.action)" else "a reply" end),
     failed: $failed, asked: $asked, waited: $waited,
     cause: (
       if $barred then "Remote Control: this session was started from another device, and the app gives such a session no box for as long as it lives"
       elif $moved then "this session began outside the app and was moved into it, and the app gives such a session no box for as long as it lives"
       elif $inherited then "the session that started this one gets no box, and this one takes that over for as long as it lives"
       elif $reply[-1].error then "the turn ended on an error, not normally"
       elif ($line | endswith("?") | not) then "the last line of the reply is no question"
       elif $rows[$from].far then "Remote Control: the prompt it answered came from another device"
       elif $command and $stored != "stored" and ($asked == "never" or $asked == "unread")
         then "Remote Control: the mod \($command.origin.name // "?") ran \($command.command) after the last prompt typed here, which the app takes for a prompt from another device"
       elif $pushed and $stored != "stored" and ($asked == "never" or $asked == "unread")
         then "Remote Control: the mod \($pushed.origin.name // "?") sent a message after the last prompt typed here, which the app takes for a prompt from another device"
       elif $bare then "the app read no decision in the last line, so its box holds a recap with no question and no button"
       elif $stored == "stored" and $first.action then "the first button is an action of the app, \($first.action)"
       elif $stored == "stored" and $report.far then "unexplained: this computer stored the box, the other device showed no button"
       elif $stored == "stored" then "unexplained: the app stored the box"
       elif $asked != "never" and ($line | test("archiv\\w* (this|the) session(?![\\w\u0027])"; "i") or test("\\b(this|the) session(?![\\w\u0027]).*archiv"; "i"))
           and $line != "Shall I archive this session now that its handoff is written?"
         then "perhaps the wording: an archive question in other words than next-step-box.md gives"
       elif ($waited // 0) >= 9
         then "the side question got no answer in time: it went out at once and the app dropped it after 10 seconds, so see whether missing-box-retry.sh had the reply written again"
       elif $tokens >= $window - 36000 then "near the compaction limit: check side-question-no-compact.sh"
       elif $failed then "the side question failed, as main.log says"
       elif $asked == "dropped" then "the side question was cancelled after \($waited // "?") seconds, as a new message does"
       elif $asked == "never" and $waiting then "another message was waiting as the turn ended, so the app went on with it"
       elif $asked == "never" and $peer
         then "perhaps Remote Control: a message from the session \($peer) came after the last prompt typed here, and closes the gate if that session counts as steered from another device"
       elif $asked == "never" then "unexplained: the app never asked its side question"
       elif $asked == "answered" then "unexplained: the app asked its side question and got an answer"
       else "unexplained" end)}' "$transcript" 2>/dev/null)"
[ -n "$found" ] || fail "no reply before that prompt in $session"

jq -r '
  def from: if . then "sent from another device" else "sent from this computer" end;
  "prompt that reports the miss: \(.at), \(.report_far | from)",
  "prompt the reply answered: \(.answered_far | from)",
  "last line of the reply: \(.line) characters",
  "tokens: \(.tokens), with compaction from about \(.limit)",
  "box in the record of the app: \({unread: "no record on this computer", none: "none", another: "only one of another reply"}[.box] // (if .first == "none" then "stored, with no question and no button" else "stored, first button \(.first)" end))",
  "side question of the app: \({never: "never asked", dropped: "asked, with no answer after \(.waited // "?") seconds", answered: "asked and answered"}[.asked] // "no record of the model calls")",
  "[AnswerBox] line in main.log: \(if .failed then "yes" else "none" end)",
  "cause: \(.cause)"' <<<"$found"

log="$root/archive/next-step-box/missing-box/checks-$(uname -s).jsonl"
grep -qsF "$(jq -r .reply <<<"$found")" "$log" && exit 0
{ mkdir -p "${log%/*}" && jq -c --arg s "$session" '{session: $s} + .' <<<"$found" >>"$log"; } 2>/dev/null ||
  echo "not logged, since this call cannot write $log"
