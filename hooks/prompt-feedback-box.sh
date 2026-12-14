#!/usr/bin/env bash

# Claude Code hook for the Prompt feedback section, run when a turn ends and
# on every prompt. In a turn a typed prompt opened, it sends the turn back
# once while the turn's last message has no Prompt feedback heading, so the
# section ends the closing reply, which in the desktop app comes right after
# the next-step box. On a prompt that repeats a reply button of the last box,
# it tells Claude that it wrote those words itself, so the section is left out.
# The turn is read from the transcript, whose format Claude Code does not
# document, so a change there makes this hook quietly pass. The last message
# comes from last_assistant_message, since Claude Code writes the transcript
# from a queue and may not have written that message yet; only when the input
# lacks the field is the turn's last text read from the transcript.
#
# When the section says the fault was Claude's and then that the prompt did not
# say something, or that saying it would have saved a step, it sends the turn
# back once too, since that blames a correction for Claude's own mistake. Both
# phrase lists are a heuristic.
#
# A prompt counts as typed unless it opens with the prompt spawner's fixed
# first words, or it is at most five words and follows a closing message whose
# last line asks a question, or an API error: the app draws such buttons from
# that question, in lowercase too, and offers Try again after the error. On
# such a prompt it also tells Claude that the words are likely a button. That
# test is a heuristic too.

set -u

command -v jq >/dev/null 2>&1 || exit 0
input="$(cat 2>/dev/null)"
transcript="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)"
[ -f "$transcript" ] || exit 0
box=mcp__ccd_turn__wrap_up
event="$(printf '%s' "$input" | jq -r '.hook_event_name // empty' 2>/dev/null)"

if [ "$event" = UserPromptSubmit ]; then
  prompt="$(printf '%s' "$input" | jq -r '.prompt // empty' 2>/dev/null)"
  if grep -F "\"$box\"" "$transcript" 2>/dev/null | jq -Rn -e --arg box "$box" --arg prompt "$prompt" '
    def trimmed: gsub("^\\s+|\\s+$"; "");
    def bare: gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "") | trimmed;
    [inputs | fromjson? // empty | select(.type == "assistant") | .message.content[]?
      | select(.type == "tool_use" and .name == $box)] | last
    | any(.input.actions[]? | .label, .message | strings; trimmed == ($prompt | bare))
  ' >/dev/null 2>&1; then
    jq -n '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext:
      "This prompt repeats a reply button of your last next-step box, words you wrote, so leave the Prompt feedback section out."}}'
    exit 0
  fi
  jq -Rn -e --arg prompt "$prompt" '
    def text: if type == "string" then . else [.[]? | select(.type == "text") | .text] | join("\n") end;
    def bare: gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "") | gsub("^\\s+|\\s+$"; "");
    ($prompt | bare | [splits("\\s+")] | length) <= 5
    and ([inputs | fromjson? // empty | select(.type == "assistant")
          | select(any(.message.content[]?; .type == "text"))] | last // {}
         | .isApiErrorMessage == true or (.message.content | text | test("\\?\\W*$")))
  ' "$transcript" >/dev/null 2>&1 || exit 0
  jq -n '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext:
    "This prompt is at most five words after a reply that ended with a question, so it is likely a reply button the app drew from that question, words you wrote, whatever their case. If it answers that question, leave the Prompt feedback section out; a correction or a new ask still gets it."}}'
  exit 0
fi

[ "$event" = Stop ] || exit 0
[ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)" = false ] || exit 0
last="$(printf '%s' "$input" | jq -c 'if has("last_assistant_message") then .last_assistant_message // "" else null end' 2>/dev/null)"
[ -n "$last" ] || exit 0

if printf '%s' "$last" | jq -e '
  strings | select(test("prompt feedback"; "i")) | sub("^[\\s\\S]*prompt feedback"; ""; "i")
  | test("(fault|mistake|misread(ing)?) was mine|my (fault|mistake|misread(ing)?)"; "i")
    and test("\\b(prompt|ask|question|message|it|you) (didn.t|did not) (say|name)|would have saved"; "i")
' >/dev/null 2>&1; then
  echo "This Prompt feedback says the fault was yours, then that the prompt left something \
out. The feedback never blames a prompt for what it or an earlier prompt gave, and a correction \
names what you got wrong, so check the prompt and the session's earlier prompts for what you \
called missing. Drop each remark on something they gave, with the rewrite built on it, and say \
what the session changed to make the mistake rarer, with the commit, or that it changed nothing \
and why. Write the section again as the turn's last message, without calling wrap_up again." >&2
  exit 2
fi

jq -Rn -e --arg box "$box" --argjson last "$last" '
  def text: if type == "string" then . else [.[]? | select(.type == "text") | .text] | join("\n") end;
  def trimmed: gsub("^\\s+|\\s+$"; "");
  def bare: gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "") | trimmed;
  [inputs | fromjson? // empty] as $lines
  | ([$lines | to_entries[] | select(.value.type == "user" and .value.origin != null) | .key]
     | last) as $turn
  | ($lines[$turn].message.content | text | bare) as $prompt
  | $lines[$turn].origin.kind == "human"
    and ([$lines[:$turn][] | select(.type == "assistant") | .message.content[]?
          | select(.type == "tool_use" and .name == $box)] | last
         | all(.input.actions[]? | .label, .message | strings; trimmed != $prompt))
    and ($prompt | startswith("Run these prompt files one after another") | not)
    and ($prompt | ([splits("\\s+")] | length) <= 5
         and ([$lines[:$turn][] | select(.type == "assistant")
               | select(any(.message.content[]?; .type == "text"))] | last // {}
              | .isApiErrorMessage == true or (.message.content | text | test("\\?\\W*$")))
         | not)
    and ($last // ([$lines[$turn:][] | select(.type == "assistant") | .message.content[]?
                    | select(.type == "text") | .text] | last // "")
         | test("prompt feedback"; "i") | not)
' "$transcript" >/dev/null 2>&1 || exit 0

echo "This turn answered a typed prompt and its last message has no Prompt feedback section. \
Write the section now as the turn's last message, without calling wrap_up again. When the \
closing reply after the next-step box only pointed back to text above it, or left out the \
answer or the steps still to do, put those in that message first." >&2
exit 2
