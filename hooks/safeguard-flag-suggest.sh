#!/usr/bin/env bash

# Claude Code hook for UserPromptSubmit. A session that Claude's safeguards
# stopped waits at its Message blocked card, and a message sent there on the
# same model is likely to be flagged too. The first prompt after such a block is
# held back with a suggestion to pick Sonnet 5.5, under which Claude Code repeats
# the prompt; the next prompt goes through. That move was tried on cyber flags
# only, so for a flag of another category the notice calls it untried and names
# a new session too. Anything missing lets the prompt through without a word.

set -u
command -v jq >/dev/null 2>&1 || exit 0

input="$(cat)"
session="$(jq -r '.session_id // ""' <<<"$input" 2>/dev/null)"
transcript="$(jq -r '.transcript_path // ""' <<<"$input" 2>/dev/null)"
case "$session" in "" | *[^A-Za-z0-9_-]*) exit 0 ;; esac
[ -f "$transcript" ] || exit 0

last="$(tail -n 300 "$transcript" | jq -R -c 'fromjson? | select(.type == "assistant" and (.isSidechain | not))
  | {uuid, stop: .message.stop_reason, model: (.message.model // ""), category: (.message.stop_details.category // "")}' \
  2>/dev/null | tail -n 1)"
[ -n "$last" ] && [ "$(jq -r '.stop' <<<"$last")" = refusal ] || exit 0
uuid="$(jq -r '.uuid // ""' <<<"$last")"
case "$uuid" in "" | *[^A-Za-z0-9-]*) exit 0 ;; esac

dir="${TMPDIR:-/tmp}/claude-safeguard-flags"
mkdir -p "$dir" 2>/dev/null || exit 0
find "$dir" -type f -mtime +7 -delete 2>/dev/null
[ "$(cat "$dir/$session" 2>/dev/null)" = "$uuid" ] && exit 0
printf '%s\n' "$uuid" >"$dir/$session" 2>/dev/null || exit 0

model="$(jq -r '.model' <<<"$last")"
case "${model#claude-}" in
  [a-z]*-[0-9]*-[0-9]*) name="$(awk -F- '{ print toupper(substr($1, 1, 1)) substr($1, 2) " " $2 "." $3 }' <<<"${model#claude-}")" ;;
  *) name="this model" ;;
esac
category="$(jq -r '.category' <<<"$last")"
[ -n "$category" ] && flagged="flagged as $category" || flagged="flagged"

if [ "$name" = "Sonnet 5.5" ]; then
  advice="Sonnet 5.5 was stopped too, so the next route is a new session whose first prompt says what the work is for. To send this message here anyway, send it again."
else
  case "$category" in
    cyber | cryptanalysis)
      advice="A message sent here on $name is likely to be stopped too. Pick Sonnet 5.5 in the model menu, the model's name under the message box (or /model in a terminal), then send your message again. If you already picked another model, just send it again." ;;
    *)
      advice="A message sent here on $name is likely to be stopped too. Picking Sonnet 5.5 in the model menu was tried only on cyber flags and may not get past this one. The other route is a new session whose first prompt says what the work is for. To send this message here anyway, send it again." ;;
  esac
fi

jq -n --arg flagged "$flagged" --arg name "$name" --arg advice "$advice" \
  '{decision: "block", reason: "Claude'"'"'s safeguards stopped the last reply of this session on \($name) (\($flagged)). \($advice)"}'
exit 0
