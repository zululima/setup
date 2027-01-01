#!/usr/bin/env bash

# Claude Code Stop hook, run with asyncRewake: it goes on in the background
# after a reply, and exit code 2 wakes the session. The desktop app builds the
# next-step box from a side question it asks once a turn ends, drops the answer
# after 10 seconds and asks again only in an SSH session, so one slow answer
# leaves the reply with no question and no Cmd+Enter button. This waits for the
# end of that side question and, when the app dropped it, has the question alone
# asked again, once per prompt, since the app asks anew at the end of every turn
# and the reply itself still stands above.
#
# Claude Code keeps each side question as a "sent" row and a "came" row that
# names it, in subagents/model-calls beside the transcript. Neither that file
# nor the app's limit is documented, so a change there makes this hook quietly
# pass. A side question that ended sooner was cancelled by a new message, and
# one the app never asked has no row: both pass. Each retry adds a line with no
# text of the chat to a log in ~/.claude/archive.

set -u
[ -z "${HARNESS_CHAT:-}" ] && [ -z "${CLAUDE_PROMPT_BATCH:-}" ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

started="$(date +%s)"
input="$(cat 2>/dev/null)"
printf '%s' "$input" | jq -e '(.last_assistant_message // "") | strings
  | test("\\?[\\s*_]*\\z")' >/dev/null 2>&1 || exit 0
session="$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null)"
transcript="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)"
case "$session" in "" | *[!A-Za-z0-9-]*) exit 0 ;; esac
[ -f "$transcript" ] || exit 0
calls="${transcript%.jsonl}/subagents/model-calls/calls.jsonl.record"
clock='def clock: capture("^(?<s>[^.]+)(?<ms>\\.[0-9]+)?Z$") | (.s + "Z" | fromdateiso8601) + ("0" + (.ms // ".0") | tonumber);'

# Prints when the side question of this reply was sent and how long it waited,
# once the app has dropped it, or "passed" once it ended another way.
ended() {
  tail -n 60 "$calls" 2>/dev/null | jq -nRr --argjson from "$((started - 3))" "$clock"'
    [inputs | fromjson? | select(.attachment.source? == "app_side_question")] as $rows
    | ([$rows[] | select(.attachment.sent and (.timestamp | clock) >= $from and (.timestamp | clock) < $from + 8)] | last // empty) as $sent
    | ([$rows[] | select(.attachment.came and .parentUuid == $sent.uuid)] | last // empty) as $came
    | (($came.timestamp | clock) - ($sent.timestamp | clock)) as $waited
    | if $came.attachment.came.isAnswered != true and $waited >= 9 then "\($sent.timestamp) \($waited * 10 | round / 10)" else "passed" end
  ' 2>/dev/null
}

end=""
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14; do
  end="$(ended)"
  [ -z "$end" ] || break
  sleep 1
done
[ -n "$end" ] && [ "$end" != passed ] || exit 0
sent="${end% *}"

# A message that came in since then opens a turn of its own, and the prompt the
# reply answered gets one retry alone, so a second slow answer ends it.
prompt="$("$(dirname "$0")/transcript-lines.sh" "$transcript" | jq -nRr --arg sent "$sent" '
  [inputs | fromjson? | select(.type == "user" and (.isSidechain | not) and (.isCompactSummary | not))] as $rows
  | if any($rows[]; (.timestamp // "") > $sent) then "newer"
    else [$rows[] | select((.origin.kind? // "human") == "human" and (.isMeta | not))] | last | .uuid // "none" end' 2>/dev/null)"
case "$prompt" in "" | newer | *[!A-Za-z0-9-]*) exit 0 ;; esac
(set -C && : >"${TMPDIR:-/tmp}/missing-box-retry-$session-$prompt") 2>/dev/null || exit 0

log="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/archive/next-step-box/missing-box/retries-$(uname -s).jsonl"
{ mkdir -p "${log%/*}" && jq -nc --arg s "$session" --arg at "$sent" --arg w "${end#* }" \
  '{session: $s, at: $at, waited: ($w | tonumber)}' >>"$log"; } 2>/dev/null

echo "The desktop app got no answer to its side question within 10 seconds, so your last reply \
shows no question box and no Ctrl+Enter or Cmd+Enter button. The app asks again when a turn ends. \
Call no tool. That reply still stands right above this turn, so write none of it again. End this \
turn with two short lines: one that says the question comes again because the app drew no button \
under it, and that question, word for word, alone on the last line. Only what the question needs \
goes between the two: the sentence that says the app has no button for it, when one stood above \
it, and the link of each pull request or issue it names." >&2
exit 2
