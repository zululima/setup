#!/usr/bin/env bash

# Claude Code UserPromptSubmit hook, for two computers that hand each other
# Claude Code prompts as <word>.md files in a synced folder, by default
# ~/Misc/claude-prompts: the Mac writes them into pending/, where a spawner on
# the Linux desktop moves each to started/ and runs it, and the session that
# ran it moves it with its <word>-report.md to done/. A file a session could not
# finish stays in started/, and nothing brings it up again. On Linux, a greeting
# alone, such as hi or moi, puts every such file in the context, in name order,
# with whether a session still runs it and how far its report got, and names the
# files in mac/ that wait for the Mac, so the greeted session runs what is left.
# Any other prompt, or the Mac, lets the prompt through without a word.

set -u

[ "${PROMPT_INBOX_OS:-$(uname)}" = Linux ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0
# The desktop app puts a system-reminder block in front of the first prompt of a No folder session.
prompt="$(jq -r '.prompt // "" | gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "")
  | gsub("^\\s+|\\s+$"; "")' 2>/dev/null)"
word="$(printf '%s' "$prompt" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z')"
printf '%s' "$word" | grep -Eqx 'hi+|hey+|hello+|hei+|moi+|moro+|morjens|moikka|heippa|terve' || exit 0
[ "${#prompt}" -le 20 ] || exit 0

dir="${CLAUDE_PROMPTS_DIR:-$HOME/Misc/claude-prompts}"
[ -d "$dir" ] || exit 0

when() {
  { stat -c %y "$1" 2>/dev/null || stat -f %Sm -t '%F %H:%M' "$1" 2>/dev/null; } | cut -c1-16
}

live="$(grep -a -o 'CLAUDE_PROMPT_BATCH=[^[:cntrl:]]*' "${PROMPT_INBOX_PROC:-/proc}"/[0-9]*/environ 2>/dev/null |
  sed 's/^.*CLAUDE_PROMPT_BATCH=//')"

list=""
for f in "$dir"/started/*.md "$dir"/pending/*.md; do
  [ -f "$f" ] || continue
  name="$(basename "$f" .md)"
  case "$name" in *-report) continue ;; esac
  stage="$(basename "$(dirname "$f")")"
  line="- $stage/$name.md, there since $(when "$f")"
  if printf '%s\n' "$live" | grep -Eq "(^|[^A-Za-z0-9_.-])$name\.md($|[^A-Za-z0-9_.-])"; then
    line="$line: a to-do session still runs it, so leave it"
  elif [ "$stage" = pending ]; then
    line="$line: the spawner has not taken it"
  fi
  report="$(dirname "$f")/$name-report.md"
  if [ -f "$report" ]; then
    gist="$(grep -v '^[[:space:]]*$' "$report" | grep -v '^#' | head -n 1 | cut -c1-200)"
    line="$line. Its report: $(sed -n '/^#/{p;q;}' "$report" | cut -c1-120)${gist:+, then \"$gist\"}"
  fi
  list="$list$line
"
done

mac=""
for f in "$dir"/mac/*.md; do
  [ -f "$f" ] || continue
  mac="$mac${mac:+, }$(basename "$f" .md)"
done

if [ -n "$list" ]; then
  text="The user greeted this desktop. These prompt files from the Mac are not done yet:
${list}Before answering the greeting, run them as the Greeting section of the cachyos skill says."
else
  text="The user greeted this desktop, and no prompt file from the Mac waits here unfinished. Say so in one line."
fi
[ -z "$mac" ] || text="$text
Waiting in mac/ for the user to type on the Mac: $mac."

jq -n --arg text "$text" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $text}}'
