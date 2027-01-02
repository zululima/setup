#!/usr/bin/env bash

# Claude Code Stop hook. A message from another session or a background run's
# notice can wake a session right after its answer, and the turn it opens then
# ends on a note about that news, with the answer above the part of the chat
# the user reads. When such a turn's closing message is under 40% as long as
# the reply before it, and that reply has 1,500 characters or more, it sends
# the turn back once to write that reply again in full, also after another Stop
# hook sent it back. Both limits are a heuristic. It backs the rule under Prose
# in CLAUDE.md that what the user is to read stands whole in the closing
# message, also when an earlier reply holds it.
#
# The turn is read from the transcript, whose format Claude Code does not
# document, so a change there makes this hook quietly pass. It leaves a Harness
# chat and the prompt spawner's sessions alone.

set -u
[ -z "${HARNESS_CHAT:-}" ] && [ -z "${CLAUDE_PROMPT_BATCH:-}" ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

input="$(cat 2>/dev/null)"
session="$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null)"
transcript="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)"
now="$(printf '%s' "$input" | jq -r '.last_assistant_message // "" | length' 2>/dev/null)"
case "$session" in "" | *[!A-Za-z0-9-]*) exit 0 ;; esac
case "$now" in "" | 0 | *[!0-9]*) exit 0 ;; esac
[ -f "$transcript" ] || exit 0

found="$("$(dirname "$0")/transcript-lines.sh" "$transcript" | tail -n 1500 | jq -Rnr --argjson now "$now" '
  def text: .message.content // "" | if type == "string" then . else map(select(.type == "text") | .text) | join("\n") end;
  [inputs | fromjson? | select(.isSidechain | not)
    | if .type == "user" then select(.isCompactSummary or (.isMeta and .origin.kind? == null) | not)
      else select(.message.model? != "<synthetic>" and (text | test("\\S"))) end] as $rows
  | ([$rows | to_entries[] | select(.value.type == "user") | .key] | last // 0) as $open
  | select($open > 0 and ($rows[$open].origin.kind? | . == "peer" or . == "task-notification"))
  | $rows[$open - 1] | select(.type == "assistant") | (text | length) as $before
  | select($before >= 1500 and $now < $before * 0.4)
  | "\($rows[$open].uuid // "none") \($before)"' 2>/dev/null)"
[ -n "$found" ] || exit 0
turn="${found% *}"
case "$turn" in *[!A-Za-z0-9-]*) exit 0 ;; esac
(set -C && : >"${TMPDIR:-/tmp}/stop-woken-answer-$session-$turn") 2>/dev/null || exit 0

echo "Another session's message or a background run's notice opened this turn, and its closing \
message has $now characters where the reply before it, which the user has not answered, has \
${found#* }. The user reads only a turn's closing message, so that reply is now out of their \
sight. Write it again in full as the turn's last message, without calling wrap_up again: the news \
in a line on top, then the whole reply as it now stands, its steps, links and last line included, \
less only what the news settled or made untrue, never a summary of it or a word that it still \
holds. If a compaction dropped it, read it in $transcript." >&2
exit 2
