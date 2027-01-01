#!/usr/bin/env bash

# Claude Code Stop hook for the rule that a session with nothing left to do
# asks in its next-step box whether to archive it, and a spawner, which handed
# its task to another session, archives itself. When the turn's next-step box
# asked nothing, the background work in flight, if any, holds a run whose name
# gives no end time or stands beside a numbered list of steps the closing message
# gives the user, and the working directory is on its repository's default
# branch, or on another that this session never worked on, it sends the turn back
# once. A shared checkout can sit on a peer session's branch while this one only
# reads or triages issues. A closing message that ends on no question goes back
# on any branch, since the app draws its buttons from that line. A turn with no
# box call, as in a session without the wrap_up tool, counts as asking nothing
# when the last line of its closing message is no question, and goes back too
# when that line asks to archive the session in any words but the one question
# known to give a reply button, since the app's box can turn such a question into
# its own archive action in place of a reply. Only an archive_session call on self
# ends a turn without the question, also beside a box with a recap alone, as the
# models skill has a spawner end, never one that archived another session.
# A turn that another Stop hook already
# sent back is checked too, since its last message is the one the box is drawn
# from. Once this hook's own feedback stands in the turn, a last line that is a
# question passes and any other goes back one time more, and nothing goes back a
# third time. The box call is read from the transcript, whose format Claude Code
# does not document, so a change there makes this hook quietly pass. It leaves alone a Harness chat,
# which the Harness service marks with HARNESS_CHAT, and a session of the prompt
# spawner, marked with CLAUDE_PROMPT_BATCH, which runs in a terminal where
# nothing can act on the question.

set -u
[ -z "${HARNESS_CHAT:-}" ] || exit 0
[ -z "${CLAUDE_PROMPT_BATCH:-}" ] || exit 0

command -v jq >/dev/null 2>&1 || exit 0
input="$(cat 2>/dev/null)"
read -r event active tasks open_ended steps < <(printf '%s' "$input" | jq -r \
  '(.background_tasks // []) as $tasks
   | "\(.hook_event_name // "") \(.stop_hook_active // false) \($tasks | length) \(
       [$tasks[] | .description? // "" | strings | select(test("^no estimate:"; "i"))] | length) \(
       if (.last_assistant_message // "" | strings
           | test("(^|\\n)[#*_\\s]*(what (you|i need)|your (next )?step|mitä (sinä )?teet|sinun)[^\\n]*\\n\\s*1[.)] "; "i"))
       then 1 else 0 end)"' 2>/dev/null)
[ "${event:-}" = Stop ] || exit 0
[ "${tasks:-}" = 0 ] || [ "${open_ended:-0}" -gt 0 ] || [ "${steps:-0}" = 1 ] || exit 0

# A session started from another one first replies only ready, as the starting
# session asks, and its task comes in the next message, so that reply passes.
printf '%s' "$input" | jq -e '(.last_assistant_message // "") | strings
  | test("\\A[\\s*_`]*ready[.\\s*_`]*\\z"; "i")' >/dev/null 2>&1 && exit 0

transcript="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)"
[ -f "$transcript" ] || exit 0
reader="$(dirname "$0")/transcript-lines.sh"
cwd="$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)"

if [ -n "$cwd" ] && branch="$(git -C "$cwd" symbolic-ref --quiet --short HEAD 2>/dev/null)"; then
  default="$(git -C "$cwd" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null)"
  default="${default#origin/}"
  if [ -n "$default" ] && [ "$branch" != "$default" ]; then
    "$reader" "$transcript" | jq -Rn -e --arg cwd "$cwd" '
      [inputs | fromjson? // empty | select(.type == "assistant") | .message.content[]?
       | select(.type == "tool_use")
       | select(
           ((.name == "Edit" or .name == "Write" or .name == "NotebookEdit")
             and ((.input.file_path // .input.notebook_path // "") | startswith($cwd + "/")))
           or (.name == "Bash" and ((.input.command // "")
             | test("git[^|;&]* (commit|push|switch|merge|rebase)|gh pr (create|edit|merge|checkout)"))))]
      | length > 0
    ' >/dev/null 2>&1 && branch_work=1
  fi
fi

# A session that loaded the gm skill, the morning routine, gets a message of its
# own: it never archives itself, and it asks about the day's steps one a reply,
# never about all of them at once, before it asks whether to archive.
kind="$("$reader" "$transcript" | jq -Rn -r --arg box mcp__ccd_turn__wrap_up '
  [inputs | fromjson? // empty] as $lines
  | ([$lines | to_entries[] | select(.value.type == "user" and .value.origin != null) | .key]
     | last) as $turn
  | [$lines[$turn:][] | select(.type == "assistant") | .message.content[]?] as $out
  | ([$out[] | select(.type == "tool_use" and .name == $box)] | last) as $call
  | ([$out[] | select(.type == "text") | .text] | last // "") as $text
  | ([$out[] | select(.type == "tool_use" and (.name | endswith("archive_session"))
        and (.input.session_id? // "") == "self")]
     | length) as $archived
  | ([$lines[] | select(.type == "assistant") | .message.content[]?
      | select(.type == "tool_use" and .name == "Skill" and (.input.skill? // "") == "gm")]
     | length) as $gm
  | (if $gm > 0 then "gm" else "plain" end) as $who
  | if $archived > 0 then empty
    elif $call != null then
      (if (($call.input.ask // "") | tostring | length) == 0
          and (($call.input.actions // []) | length) == 0
       then "\($who) box" else empty end)
    elif ($text | test("\\S"))
      and (($text | split("\n") | map(select(test("\\S"))) | last)
           | test("\\?[*_`)\\s]*$") | not)
    then "\($who) line"
    elif ($text | split("\n") | map(select(test("\\S"))) | last // "")
         | (test("archiv\\w* (this|the) session(?![\\w\u0027])"; "i")
            or test("\\b(this|the) session(?![\\w\u0027]).*archiv"; "i"))
           and (gsub("^[\\s*_`>]+|[\\s*_`]+$"; "")
                != "Shall I archive this session now that its handoff is written?")
    then "archive line"
    else empty end
' 2>/dev/null)"
[ -n "$kind" ] || exit 0
case "${branch_work:+work} $kind" in
  "work plain line" | "work gm line") ;;
  work*) exit 0 ;;
esac

# A run whose name opens with no estimate: often waits on a step the user takes,
# such as a tap on a watch, so its turn goes back once for a question on that step.
if [ "$tasks" != 0 ]; then
  [ "$kind" != "archive line" ] || exit 0
  "$reader" "$transcript" | jq -Rn -e '
    [inputs | fromjson? // empty] as $lines
    | ([$lines | to_entries[] | select(.value.type == "user" and .value.origin != null) | .key]
       | last) as $turn
    | [$lines[$turn:][] | select(.type == "user") | .message.content | strings
       | select(test("run in flight has no end time|steps beside a background run"))]
    | length > 0
  ' >/dev/null 2>&1 && exit 0
  why="a background run in flight has no end time"
  [ "${steps:-0}" = 1 ] && why="it gives the user steps beside a background run"
  echo "The reply asks nothing, and $why. When that run \
waits on a step the user takes, such as a tap on a watch or a password, or the reply gives the \
user any step, the next-step box asks about that step: call wrap_up again where the session has \
that tool, with that question and a first button that names the step in the user's words, such as \
I tapped Start, which Cmd+Enter presses, then write the closing message whole after that call, \
ending with that question alone on its last line, since the app can cut the text before the call to \
a summary. In a session without that tool the reply still stands in the chat right above this, so \
write none of it again: end this turn with the question alone on its last line, under at most one \
line on what it is about. Only a run that waits on no step of the user's, with nothing for them to \
choose, ends without one: then end this turn with one line that names the run it waits on." >&2
  exit 2
fi

# Two send-backs per turn at most: a turn that any Stop hook sent back runs this
# hook again with stop_hook_active set. The second one is for a message
# whose last line is still no question, which leaves Cmd+Enter nothing to press.
if [ "${active:-}" = true ]; then
  ends=other
  printf '%s' "$input" | jq -e '(.last_assistant_message // "") | strings
    | split("\n") | map(select(test("\\S"))) | last // "" | test("\\?[*_`)\\s]*$")
  ' >/dev/null 2>&1 && ends=question
  "$reader" "$transcript" | jq -Rn -e --arg ends "$ends" '
    [inputs | fromjson? // empty] as $lines
    | ([$lines | to_entries[] | select(.value.type == "user" and .value.origin != null) | .key]
       | last) as $turn
    | [$lines[$turn:][] | select(.type == "user") | .message.content | strings
       | select(test("closing message ends with no question|next-step box asked nothing|asks to archive the session in the words"))]
    | length > (if $ends == "question" then 0 else 1 end)
  ' >/dev/null 2>&1 && exit 0
fi

# A spawner archives itself once its start_session call returned, as the models
# skill says, so only a session that made that call itself is told to. A
# session started from a fork of its spawner's transcript holds the spawner's
# calls under the spawner's session id.
sid="$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null)"
spawner=""
if "$reader" "$transcript" | jq -Rn -e --arg sid "$sid" '
  [inputs | fromjson? // empty | select(.type == "assistant" and .sessionId == $sid)
   | .message.content[]? | select(.type == "tool_use" and (.name // "" | endswith("start_session")))]
  | length > 0
' >/dev/null 2>&1; then
  spawner="A spawner, a session that handed its task to another or started the next job's session \
with nothing else left, asks nothing: when every call of the hand-over returned without an error, \
call archive_session with self now, as the turn's last call, and write nothing more. "
fi

if [ "$kind" = "gm line" ]; then
  echo "The closing message ends with no question. A gm session with no job offer and no other \
question open asks about the first step of its Next list that the user takes by hand, can finish \
now and was not asked about yet, such as \"Have you posted the draft?\", as the step \
questions of the gm skill's next.md say. Once each has had its question, it writes its handoff.md, \
as the archive rule in ~/.claude/CLAUDE.md says, and asks \"Shall I archive this session now that \
its handoff is written?\", Archive as the first answer. With no wrap_up call, the message's last \
line is the next-step box. That reply still stands in the chat right above this, so write none of \
it again: end this turn with that question alone on its last line, where the app draws its buttons, \
under at most one line on what it is about. Only a session that has the wrap_up tool calls it with \
the question first and then writes the closing message whole after it, since the app can cut the \
text before that call to a summary. It never archives itself, also after it started a \
session, and never asks about all the day's steps at once." >&2
  exit 2
fi

if [ "$kind" = "plain line" ]; then
  echo "The closing message ends with no question and no background work is in flight. With no \
wrap_up call, the message's last line is the next-step box. That reply still stands in the chat \
right above this, so write none of it again: end this turn with the question alone on its last \
line, where the app draws its buttons, under at most one line on what it is about. Only a session \
that has the wrap_up tool calls it with the question first and then writes the closing message \
whole after it, since the app can cut the text before that call to a summary. When nothing \
is left for the user or the session to do, its PRs merged, closed or left for others to merge or \
answer, the session first writes its handoff.md, as the archive rule in ~/.claude/CLAUDE.md says, \
and that question reads \"Shall I archive this session now that its handoff is written?\", Archive \
as the first answer, so a yes leads straight to archive_session. \
${spawner}No last message ends without a question, the one that answers this included. Work of the \
session's own that needs no answer, such as a mirrored edit not yet committed, is done now, and \
work that needs the user's go, such as a merge, has the question ask for it. What waits on someone \
else for days, such as a secret a colleague sets, goes into handoff.md with every go the user \
gave, and the question asks for the go on the session's next step after that wait or, once that go \
is given, whether to archive the session. Work handed to a prompt file for the other machine gets \
a question too, such as a choice that work waits on or whether to archive the session. When the \
user's answer is left, the question asks it, the session's pick first. When a step the user takes \
is left, a draft to send included, the question asks whether it is done, its first answer naming \
the step in the user's words, such as Sent to Sam, or Done for several." >&2
  exit 2
fi

if [ "$kind" = "archive line" ]; then
  echo "The closing message asks to archive the session in the words of the app's own archive \
action, or in other words than the one question known to give a reply button, and the app's \
next-step box drawn from the last line can then offer that action, which Ctrl+Enter does not \
press, in place of a reply. Write its handoff.md first if it is not written \
yet. That reply still stands in the chat right above this, so write none of it again. End this \
turn with one line that says where the handoff is, and then \"Shall I archive this session now \
that its handoff is written?\" alone on its last line, so the box offers the reply first." >&2
  exit 2
fi

if [ "$kind" = "gm box" ]; then
  echo "The next-step box asked nothing. A gm session with no job offer and no other question \
open asks about the first step of its Next list that the user takes by hand, can finish now and \
was not asked about yet, such as \"Have you posted the draft?\", as the step questions of \
the gm skill's next.md say: call wrap_up again with that question, its first button, which \
Cmd+Enter presses, saying that the step is done, such as Posted it, and Not yet as its second. \
Once each has had its question, write its handoff.md, as the archive rule in ~/.claude/CLAUDE.md \
says, and call wrap_up again with \"Shall I archive this session now that its handoff is \
written?\", Archive as its first button, a reply rather than the app's archive action, and Not yet \
as its second. Then end the message by asking that question too. It never archives itself, also \
after it started a session, and never asks about all the day's steps at once." >&2
  exit 2
fi

echo "The next-step box asked nothing and no background work is in flight. When nothing is left \
for the user or the session to do, its PRs merged or closed, the box asks whether to archive the \
session: write its handoff.md, as the archive rule in ~/.claude/CLAUDE.md says, then call wrap_up \
again with \"Shall I archive this session now that its handoff is written?\", Archive as its first \
button, a reply rather \
than the app's archive action, which Cmd+Enter presses, and Not yet as its second, then end the \
message by asking it too. ${spawner}No last message ends without a question, the one that answers \
this included, unless a background run is in flight. What waits on someone else for days, such as \
a secret a colleague sets or a PR others merge, goes into handoff.md with every go the user gave: \
call wrap_up again now with a question that asks for the go on the session's next step after that \
wait or, once that go is given, whether to archive the session. After an error of a hand-over the \
question asks whether to try it again. A step the user can take only once a run the session can \
watch has ended, such as a test after a scheduled run, is asked about after it: start a \
background wait on that run now, name it and when the question will come in a last message, and \
call wrap_up no more this turn. When it waits on someone else and the user is to say when that \
wait is over, such as a memo to be posted, call wrap_up again now asking whether it is over, its \
first button the user's word that it is, such as Memo is up, which Cmd+Enter presses, then end \
the message by asking it too. Work of the session's own that needs no answer, such as a mirrored \
edit not yet committed, is done now. For work handed to a prompt file for the other machine, call \
wrap_up again now with a question all the same, such as a choice that work waits on, a step of \
the user's that comes after it or whether to archive the session, then end the message by asking \
it too. When the user's answer is left, the box should have asked it: call wrap_up again now with \
that question, its first button the session's pick, which Cmd+Enter presses. When a step the user \
takes is left, such as a test, a drive of theirs or a draft to send, the box should have asked \
whether it is done: call wrap_up again now with that question and a first button that names the \
step in the user's words, such as Sent to Sam, or Done for several, which Cmd+Enter presses, then \
end the message by asking it too." >&2
exit 2
