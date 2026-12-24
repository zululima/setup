#!/usr/bin/env bash

# Claude Code hook for the feedback on the prompt, a few plain lines with no
# heading that end each reply, run when a turn ends and on every prompt. In a
# turn a typed prompt opened, it sends the turn back once while none of the
# last three paragraphs of the turn's last message, code blocks left out, says
# prompt or kehote, so the feedback ends the closing reply, which in the
# desktop app comes right after the next-step box. On a prompt that repeats a
# reply button of the last box, it tells Claude that it wrote those words
# itself, so the feedback is left out.
# The turn is read from the transcript, whose format Claude Code does not
# document, so a change there makes this hook quietly pass. The last message
# comes from last_assistant_message, since Claude Code writes the transcript
# from a queue and may not have written that message yet; only when the input
# lacks the field is the turn's last text read from the transcript.
#
# When those paragraphs say the fault was Claude's and then that the prompt did
# not say something, or that saying it would have saved a step, it sends the
# turn back once too, since that blames a correction for Claude's own mistake.
# So it does when a paragraph of the message says the fault was Claude's and
# that the session changed nothing. When those paragraphs say a part of the
# prompt reads two ways and that the turn built both readings, it sends the
# turn back once as well, since building both settles that part without the
# user. These word lists are a heuristic.
#
# A prompt counts as typed unless it opens with the prompt spawner's fixed
# first words, or it is at most five words and follows a closing message whose
# last line asks a question, or an API error: the app draws such buttons from
# that question, in lowercase too, and offers Try again after the error. On
# such a prompt it also tells Claude that the words are likely a button. That
# test is a heuristic too. On a spawner prompt it tells Claude that the user
# typed none of it, so the section stays out of that turn and of every turn
# that continues it.
#
# The desktop app resumes a turn by itself after a failed request, a quit,
# sleep or a usage limit, with a message the transcript can mark as typed.
# That message counts as part of the turn it resumes: the prompt before it
# decides whether feedback is due, and Claude is told that the app wrote it.
#
# It leaves a Harness chat alone, which the Harness service marks with
# HARNESS_CHAT.

set -u
[ -z "${HARNESS_CHAT:-}" ] || exit 0

command -v jq >/dev/null 2>&1 || exit 0
input="$(cat 2>/dev/null)"
transcript="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)"
event="$(printf '%s' "$input" | jq -r '.hook_event_name // empty' 2>/dev/null)"
app='test("^[^\\n]{0,60}while you were working[^\\n]{0,60}\\. Please continue from where you left off\\.")'
if [ "$event" = UserPromptSubmit ] && printf '%s' "$input" | jq -e '.prompt // ""
    | gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "") | gsub("^\\s+"; "")
    | startswith("Run these prompt files one after another")' >/dev/null 2>&1; then
  jq -n '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext:
    "The prompt spawner wrote this prompt, and other sessions wrote the files it runs, so the user typed none of it. Leave the Prompt feedback section out of this turn and of every turn that continues it, such as one after a usage limit resets."}}'
  exit 0
fi
[ -f "$transcript" ] || exit 0
reader="$(dirname "$0")/transcript-lines.sh"
box=mcp__ccd_turn__wrap_up

if [ "$event" = UserPromptSubmit ]; then
  prompt="$(printf '%s' "$input" | jq -r '.prompt // empty' 2>/dev/null)"
  if printf '%s' "$prompt" | jq -Rs -e 'gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "")
      | gsub("^\\s+"; "") | '"$app" >/dev/null 2>&1; then
    jq -n '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext:
      "The desktop app sent this message by itself to resume the turn before it, so the user typed none of it: give no feedback on it. Feedback on the prompt that turn answers still ends the reply when the user typed that prompt."}}'
    exit 0
  fi
  if "$reader" "$transcript" "\"$box\"" | jq -Rn -e --arg box "$box" --arg prompt "$prompt" '
    def trimmed: gsub("^\\s+|\\s+$"; "");
    def bare: gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "") | trimmed;
    [inputs | fromjson? // empty | select(.type == "assistant") | .message.content[]?
      | select(.type == "tool_use" and .name == $box)] | last
    | any(.input.actions[]? | .label, .message | strings; trimmed == ($prompt | bare))
  ' >/dev/null 2>&1; then
    jq -n '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext:
      "This prompt repeats a reply button of your last next-step box, words you wrote, so leave the feedback on the prompt out."}}'
    exit 0
  fi
  "$reader" "$transcript" | jq -Rn -e --arg prompt "$prompt" '
    def text: if type == "string" then . else [.[]? | select(.type == "text") | .text] | join("\n") end;
    def bare: gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "") | gsub("^\\s+|\\s+$"; "");
    ($prompt | bare | [splits("\\s+")] | length) <= 5
    and ([inputs | fromjson? // empty | select(.type == "assistant")
          | select(any(.message.content[]?; .type == "text"))] | last // {}
         | .isApiErrorMessage == true or (.message.content | text | test("\\?\\W*$")))
  ' >/dev/null 2>&1 || exit 0
  jq -n '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext:
    "This prompt is at most five words after a reply that ended with a question, so it is likely a reply button the app drew from that question, words you wrote, whatever their case. If it answers that question, leave the feedback on the prompt out; a correction or a new ask still gets it."}}'
  exit 0
fi

[ "$event" = Stop ] || exit 0
[ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)" = false ] || exit 0
last="$(printf '%s' "$input" | jq -c 'if has("last_assistant_message") then .last_assistant_message // "" else null end' 2>/dev/null)"
[ -n "$last" ] || exit 0

ending='gsub("```[\\s\\S]*?```"; "") | [splits("\n\\s*\n") | select(test("\\S"))] | .[-3:] | join("\n\n")'
about='test("\\bprompt|kehot|rewrit|uudelleen ?kirjoit|kirjoitettuna uudelleen"; "i")'
if printf '%s' "$last" | jq -e "
  strings | $ending | select($about)"'
  | test("(fault|mistake|misread(ing)?) was mine|my (fault|mistake|misread(ing)?)"; "i")
    and test("\\b(prompt|ask|question|message|it|you) (didn.t|did not) (say|name)|would have saved"; "i")
' >/dev/null 2>&1; then
  echo "This feedback on the prompt says the fault was yours, then that the prompt left something \
out. The feedback never blames a prompt for what it or an earlier prompt gave, and a correction \
names what you got wrong, so check the prompt and the session's earlier prompts for what you \
called missing. Drop each remark on something they gave, with the rewrite built on it, and say \
what the session changed to make the mistake rarer, with the commit. Write the feedback again as \
plain lines with no heading at the end of the turn's last message, without calling wrap_up \
again." >&2
  exit 2
fi

if printf '%s' "$last" | jq -e '
  strings | gsub("```[\\s\\S]*?```"; "") | splits("\n\\s*\n")
  | select(test("(fault|mistake|misread(ing)?) was mine|my (fault|mistake|misread(ing)?)"; "i")
      and test("\\b(changed nothing|changed no rules?|made no changes?)\\b"; "i"))
' >/dev/null 2>&1; then
  echo "This reply says the fault was yours and that the session changed nothing. A rule that \
already covered the mistake is no reason to change nothing, as ~/.claude/CLAUDE.md says: make the \
change now in what let the turn skip that rule, such as a hook or an on-demand file, commit it, \
and write the closing message again in full as the turn's last message, naming the file and its \
commit, without calling wrap_up again." >&2
  exit 2
fi

if printf '%s' "$last" | jq -e "
  strings | $ending"'
  | test("could (mean|be read)|reads? (it )?(two|both) ways|two readings|either reading"; "i")
    and test("\\bso I (did|built|made|kept|added|went with) (them )?both\\b"; "i")
' >/dev/null 2>&1; then
  echo "This reply says a part of the prompt reads two ways and that you built both readings. \
~/.claude/CLAUDE.md asks such a part before it is built, and building both settles it without \
the user too, as when a mark meant for one place shows twice. Ask now in the next-step box which \
reading the user wants, with their words as one option and your pick marked recommended, say \
what each one leaves in place of what you built, and write the closing message again in full as \
the turn's last message, without calling wrap_up again." >&2
  exit 2
fi

"$reader" "$transcript" | jq -Rn -e --arg box "$box" --argjson last "$last" "def ending: $ending;"'
  def text: if type == "string" then . else [.[]? | select(.type == "text") | .text] | join("\n") end;
  def trimmed: gsub("^\\s+|\\s+$"; "");
  def bare: gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "") | trimmed;
  [inputs | fromjson? // empty] as $lines
  | ([$lines | to_entries[] | select(.value.type == "user" and .value.origin != null)
      | select(.value.message.content | text | bare | '"$app"' | not) | .key]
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
         | ending | '"$about"' | not)
' >/dev/null 2>&1 || exit 0

echo "This turn answered a typed prompt and the end of its last message says nothing about that \
prompt. Write a few plain lines of feedback on it now, with no heading or label, at the end of the \
turn's last message, before any closing question, without calling wrap_up again. When the \
closing reply after the next-step box only pointed back to text above it, or left out the \
answer or the steps still to do, put those in that message first." >&2
exit 2
