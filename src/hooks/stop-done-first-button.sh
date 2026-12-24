#!/usr/bin/env bash

# Claude Code Stop hook for the rule that a reply whose steps end with a reply
# to give about a step the session takes, after steps the user carries out by
# hand, has its next-step box ask both at once, its first button Done together
# with the session's recommended reply, as in "Done, request the review", so
# Cmd+Enter ends the steps and gives the go. When the closing message's last
# numbered list ends with a step that opens with Reply or Answer and names
# "whether I", or opens with Vastaa and holds a verb such as painanko, an
# earlier step of that list is no such reply, and the first button of the
# turn's last box starts with neither Done nor Valmis, it sends the turn back
# once. It lets through a box that asks whether someone else's part is over,
# one that opens with Has, Have, Is, Are, Did or Onko and a subject other than
# you, a turn whose box has no buttons, which archive-when-done.sh covers, and
# a session that loaded the gm skill, whose Next list asks no such question.
# The box call is read from the transcript, whose format Claude Code does not
# document, so a change there makes this hook quietly pass. The step and wait
# tests are a heuristic. It leaves a Harness chat alone, which the Harness
# service marks with HARNESS_CHAT.

set -u
[ -z "${HARNESS_CHAT:-}" ] || exit 0

command -v jq >/dev/null 2>&1 || exit 0
input="$(cat 2>/dev/null)"
[ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)" = false ] || exit 0
last="$(printf '%s' "$input" | jq -r '.last_assistant_message // empty' 2>/dev/null)"
transcript="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)"
[ -n "$last" ] && [ -f "$transcript" ] || exit 0

label="$("$(dirname "$0")/transcript-lines.sh" "$transcript" | jq -Rn -r --arg box mcp__ccd_turn__wrap_up --arg last "$last" '
  def reply: test("^[*_]*(reply|answer)\\b[\\s\\S]*\\bwhether I\\b"; "i")
    or test("^[*_]*vastaa\\b[\\s\\S]*\\b\\w+nk[oö]\\b"; "i");
  def steps: split("\n")
    | reduce .[] as $l ({fence: false, out: []};
        if ($l | test("^\\s*(```|~~~)")) then .fence = (.fence | not)
        elif .fence then . else .out += [$l] end)
    | [.out[] | capture("^ {0,3}(?<n>\\d+)[.)]\\s+(?<t>.*)")?]
    | (map(.n == "1") | rindex(true)) as $start
    | if $start == null then [] else .[$start:] end;
  ($last | steps) as $steps
  | select(($steps | length) >= 2 and ($steps | last | .t | reply)
           and any($steps[:-1][]; .t | reply | not))
  | [inputs | fromjson? // empty] as $lines
  | select([$lines[] | select(.type == "assistant") | .message.content[]?
            | select(.type == "tool_use" and .name == "Skill" and (.input.skill? // "") == "gm")]
          | length == 0)
  | ([$lines | to_entries[] | select(.value.type == "user" and .value.origin != null) | .key]
     | last // 0) as $turn
  | ([$lines[$turn:][] | select(.type == "assistant") | .message.content[]?
      | select(.type == "tool_use" and .name == $box)] | last | .input // {}) as $call
  | (($call.actions // [])[0].label // "" | tostring) as $label
  | select($label != "" and ($label | test("^\\s*(done|valmis)\\b"; "i") | not))
  | select(($call.ask // "" | tostring)
           | test("^\\s*(has|have|is|are|did|onko|ovatko)\\s+(?!you\\b)"; "i") | not)
  | $label
' 2>/dev/null)"
[ -n "$label" ] || exit 0

echo "The closing message's steps end with a reply to give about a step you take, after steps \
the user carries out by hand, and the next-step box's first button, \"$label\", does not say \
Done. The box asks both at once: call wrap_up again now with one question on the hand steps and \
your step, its first button Done together with your recommended reply, such as \"Done, request \
the review\", Valmis in a Finnish box, which Cmd+Enter presses, so one key ends the steps and \
gives the go. When the hand steps wait on someone else, the box asks instead whether that wait \
is over, its first button the user's word that it is, such as \"Memo is up\". Then write the \
closing message again in full after it, its steps and Prompt feedback section included." >&2
exit 2
