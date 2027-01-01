#!/usr/bin/env bash

# Claude Code hook for the feedback on the prompt, a few plain lines with no
# heading that end each reply, run when a turn ends and on every prompt. In a
# turn a typed prompt opened, it sends the turn back once while none of the
# last three paragraphs of the turn's last message, code blocks left out, says
# prompt or kehote, gives a rewrite or speaks of the prompt by another word, as
# in "Your question was clear.", so the feedback ends the closing reply, which
# in the desktop app comes right after the next-step box. On a prompt that
# repeats a reply button of the last box, it tells Claude that it wrote those
# words itself, so the feedback is left out. The turn is read from the
# transcript, whose format Claude Code does not document, so a change there
# makes this hook quietly pass. The last message comes from
# last_assistant_message, since Claude Code writes the transcript from a queue
# and may not have written that message yet; only when the input lacks the
# field is the turn's last text read from the transcript.
#
# When those paragraphs say the fault was Claude's and then that the prompt did
# not say something, or that saying it would have saved a step, it sends the
# turn back once too, since that blames a correction for Claude's own mistake.
# So it does when a paragraph of the message says the fault was Claude's and
# that the session changed nothing, or when the last three own a fault and name
# no commit, .md file or path under ~/.claude, in a turn that wrote no rule,
# skill, hook or note. When those paragraphs say a part of the prompt reads two
# ways and that the turn built both readings, it sends the turn back once as
# well, since building both settles that part without the user. And so it does
# when they say that Claude picked, chose, assumed, guessed or went with
# something, call no word of the prompt one that can mean two things, and give
# a rewritten prompt with no word to fill in, such as x, and no "or", since
# that states Claude's pick as the user's own. These word lists are a
# heuristic.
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
other='\\b(your (question|message|answer|reply|request|pushback)|the (question|paste|screenshot))s? (was|were) (clear|enough|fair|fine|all i needed)\\b'
other="$other"'|\"[^\"\\n]+\" (was|were) (clear|enough)\\b|\\bi read \"[^\"\\n]+\" as\\b|\\bnothing to guess\\b'
other="$other"'|\\b(asking|saying|naming) [^.\\n]+ would have (named|saved|settled)\\b'
other="$other"'|\\b(kysymy|viesti|vastau)\\w* (oli(vat)? sel[kv]|riitti)'
about='test("\\bprompt|kehot|rewrit|uudelleen ?kirjoit|kirjoitettuna uudelleen|'"$other"'"; "i")'
if printf '%s' "$last" | jq -e "
  strings | $ending | select($about)"'
  | test("(fault|mistake|misread(ing)?) was mine|my (fault|mistake|misread(ing)?)"; "i")
    and test("\\b(prompt|ask|question|message|it|you) (didn.t|did not) (say|name)|would have saved"; "i")
' >/dev/null 2>&1; then
  echo "This feedback on the prompt says the fault was yours, then that the prompt left something \
out. The feedback never blames a prompt for what it or an earlier prompt gave, and a correction \
names what you got wrong, so check the prompt and the session's earlier prompts for what you \
called missing. Drop each remark on something they gave, with the rewrite built on it, and say \
what the session changed to make the mistake rarer, with the commit. That reply still stands in \
the chat right above this, so write none of it again. End this turn with the feedback as it should \
read, in plain lines with no heading, and then the reply's closing question, word for word, alone \
on the last line, since the app draws its buttons from the turn's last message alone, without \
calling wrap_up again." >&2
  exit 2
fi

if printf '%s' "$last" | jq -e '
  strings | gsub("```[\\s\\S]*?```"; "") | splits("\n\\s*\n")
  | select(test("(fault|mistake|misread(ing)?) was mine|my (fault|mistake|misread(ing)?)"; "i")
      and test("\\b(changed nothing|changed no rules?|made no changes?)\\b"; "i"))
' >/dev/null 2>&1; then
  echo "This reply says the fault was yours and that the session changed nothing. A rule that \
already covered the mistake is no reason to change nothing, as ~/.claude/CLAUDE.md says: make the \
change now in what let the turn skip that rule, such as a hook or an on-demand file, and commit \
it. That reply still stands in the chat right above this, so write none of it again. End this turn \
with what you changed, naming the file and its commit, and then the reply's closing question, word \
for word, alone on the last line, since the app draws its buttons from the turn's last message \
alone, without calling wrap_up again." >&2
  exit 2
fi

own='test("\\b(fault|mistake|misread(ing)?) (was|is) (all )?mine\\b|\\bmy (own )?(fault|mistake|misread(ing)?)\\b|\\bI(.ll| will) keep that in mind\\b|\\bmy (last |first |earlier )?(question|step|reply|answer)s? should have\\b|\\bI should have (?!(the|a|an|it|that|this|them|your)\\b)|\\b(vika|virhe) oli minun\\b"; "i")'
if printf '%s' "$last" | jq -e "
  strings | $ending | ($own)"'
    and (test("/commit/[0-9a-f]{7}|~/\\.claude/|\\.md\\b") | not)
' >/dev/null 2>&1 && "$reader" "$transcript" | jq -Rn -e '
  def text: if type == "string" then . else [.[]? | select(.type == "text") | .text] | join("\n") end;
  def bare: gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "") | gsub("^\\s+|\\s+$"; "");
  "(\\.md\\b|\\.claude/(hooks|rules|on-demand|skills|mods|workflows|agents|commands|settings))" as $kept
  | [inputs | fromjson? // empty] as $lines
  | ([$lines | to_entries[] | select(.value.type == "user" and .value.origin != null)
      | select(.value.message.content | text | bare | '"$app"' | not) | .key]
     | last) as $turn
  | $lines[$turn].origin.kind == "human"
    and ([$lines[$turn:][] | select(.type == "assistant") | .message.content[]?
          | select(.type == "tool_use")
          | if .name == "Bash" then .input.command // ""
              | test("sync\\.sh[^|;&]*--commit|(^|[^0-9&])>>?\\s*[\"\u0027]?[^\\s|;&<]*" + $kept
                  + "|\\b(tee|cp|mv|sed -i|perl -i)[^\\n]*" + $kept)
            else (.name | test("^(Edit|Write|MultiEdit)$"))
              and (.input.file_path // "" | test($kept)) end]
         | any | not)
' >/dev/null 2>&1; then
  echo "This reply says the fault was yours and names no change, and this turn wrote no rule, skill, \
hook or note. ~/.claude/CLAUDE.md asks for that change in the same turn, never only an apology or a \
promise: make it now in what let the mistake happen and commit it, or, when it is already made, \
such as by an agent, name that one. That reply still stands in the chat right above this, so write \
none of it again. End this turn with what you changed, naming the file and its commit, and then the \
reply's closing question, word for word, alone on the last line, since the app draws its buttons \
from the turn's last message alone, without calling wrap_up again." >&2
  exit 2
fi

if printf '%s' "$last" | jq -e "
  strings | $ending"'
  | test("could (mean|be read)|reads? (it )?(two|both) ways|two readings|either reading"; "i")
    and test("\\bso I (did|built|made|kept|added|went with) (them )?both\\b"; "i")
' >/dev/null 2>&1; then
  echo "This reply says a part of the prompt reads two ways and that you built both readings. \
~/.claude/CLAUDE.md asks such a part before it is built, and building both settles it without \
the user too, as when a mark meant for one place shows twice. Ask now which reading the user \
wants. That reply still stands in the chat right above this, so write none of it again. End this \
turn with the readings, lettered, their words as one option and your pick marked recommended, each \
with what it leaves in place of what you built, and then that question alone on the last line, \
since the app draws its buttons from the turn's last message alone, without calling wrap_up \
again." >&2
  exit 2
fi

if printf '%s' "$last" | jq -e "
  strings | $ending"'
  | [splits("\\bRewritten:"; "i")]
  | length > 1
    and (.[-2]
         | test("\\bI (just )?(picked|chose|assumed|guessed|went with)\\b")
           and (test("could (also )?(mean|be read|have meant)|\\bmeant?\\b|reads? (it )?(two|both|either)|either reading|\\b(fault|mistake)\\b|(only|just) (a|the|two) links?\\b"; "i") | not))
    and (.[-1] | [splits("\n\\s*\n")][0] | test("\\b[xyz]\\b| or "; "i") | not)
' >/dev/null 2>&1; then
  echo "This feedback says that you picked or assumed something the prompt left open, and the \
rewritten prompt holds no word to fill in, so it states your pick as the user's own. In the \
rewrite put a word to fill in where the pick stands, such as \`app x\`, or both choices, such as \
\`png or svg\`, or leave the pick out. Only your reading of a word that can mean two things stays \
as you read it. That reply still stands in the chat right above this, so write none of it again. \
End this turn with the feedback as it should read, in plain lines with no heading, and then the \
reply's closing question, word for word, alone on the last line, since the app draws its buttons \
from the turn's last message alone, without calling wrap_up again." >&2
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
prompt. That reply still stands in the chat right above this, so write none of it again. End this \
turn with a few plain lines of feedback on the prompt, with no heading or label, and then the \
reply's closing question, word for word, alone on the last line, since the app draws its buttons \
from the turn's last message alone, without calling wrap_up again. When that reply only pointed \
back to text above the next-step box, or left out the answer or a step still to do, those go \
before the feedback." >&2
echo "When the prompt was already as good as it could be, one line such as \"Your prompt was clear \
as it was.\" is enough: look for no flaw to name." >&2
exit 2
