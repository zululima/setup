#!/usr/bin/env bash

# Claude Code hook that has Claude read the models skill again before it asks
# which model and effort to start work on. As a PreToolUse hook on the desktop
# app's wrap_up it reads the question and the button labels, and when they
# name a Claude model and an effort level while nothing in the turn so far has
# read limits.md or flags.md of skills/models, it sends the call back. A shell
# command counts when it names either file whole, in braces, in a loop's list or
# after a cd, or by a *.md glob. A copy of the skill that loaded earlier in the
# session, one a compaction kept included, can be older than the files, which
# decide the picks and their order.

set -u

command -v jq >/dev/null 2>&1 || exit 0
input="$(cat 2>/dev/null)"
text="$(printf '%s' "$input" | jq -r '
  select(.tool_name // "" | endswith("wrap_up"))
  | [.tool_input.ask // "", (.tool_input.actions // [] | .[]? | .label // "")]
  | join(" ")' 2>/dev/null)"
[ -n "$text" ] || exit 0
printf '%s' "$text" | grep -qiE '\b(opus|fable|sonnet|haiku)\b' || exit 0
printf '%s' "$text" | grep -qiE '\b(effort|low|medium|high|xhigh)\b' || exit 0

transcript="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)"
[ -f "$transcript" ] || exit 0
reads="$(tail -n 3000 "$transcript" | jq -sr '
  (map(.type == "user" and (.message.content | type) == "string") | rindex(true)) as $start
  | if $start == null then "unknown" else
      [.[$start:][] | select(.type == "assistant") | .message.content[]?
       | select(.type == "tool_use")
       | (.input.file_path // .input.command // "")
       | select(test("skills/models\\b") and test("\\b(limits|flags)(\\.md|[,}])"
           + "|for \\w+ in [^;]*\\b(limits|flags)\\b|skills/models[\\s\\S]*\\*\\.md"))]
      | length end' 2>/dev/null)"
[ "$reads" = 0 ] || exit 0

cat >&2 <<'EOF'
Sent back by ~/.claude/hooks/models-reread.sh: this question names a model and
an effort, and nothing in this turn has read ~/.claude/skills/models/limits.md.
A copy of the skill from earlier in the session can be older than the file,
and the file decides the picks, their order and which one the first button
takes. Read that file again, with the offer bullets of SKILL.md, then call
wrap_up with the question as they give it.
EOF
exit 2
