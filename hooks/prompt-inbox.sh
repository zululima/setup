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
# A to-do session whose transcript has not changed for PROMPT_INBOX_IDLE_MIN
# minutes (default 30) is called stopped, with its tmux pane, since one that
# ended its turn with a file left waits for input nobody types.
# The day's first other prompt on Linux, outside a to-do session, gets the same
# check, and when a file waits that no to-do session runs, the session is told
# to start a session whose prompt is hi. PROMPT_INBOX_STATE names the file that
# holds the day of the last check. Any other prompt on Linux lets the prompt
# through without a word.
# On the Mac, a prompt a person typed moves each file waiting directly in mac/ to
# mac/started/, so that one session alone claims it, and tells the session to
# offer a session that runs it. gm, which starts them itself, and a prompt that
# runs one of them are let through, and PROMPT_INBOX_MAC_STATE records each file
# claimed, so a file put back into mac/ waits for the next day.

set -u

os="${PROMPT_INBOX_OS:-$(uname)}"
case "$os" in Linux | Darwin) ;; *) exit 0 ;; esac
command -v jq >/dev/null 2>&1 || exit 0
# The desktop app puts a system-reminder block in front of the first prompt of a No folder session.
prompt="$(jq -r '.prompt // "" | gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "")
  | gsub("^\\s+|\\s+$"; "")' 2>/dev/null)"
word="$(printf '%s' "$prompt" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z')"
greeting=""
if printf '%s' "$word" | grep -Eqx 'hi+|hey+|hello+|hei+|moi+|moro+|morjens|moikka|heippa|terve' &&
  [ "${#prompt}" -le 20 ]; then
  greeting=1
fi
today="$(date +%F)"
dir="${CLAUDE_PROMPTS_DIR:-$HOME/Misc/claude-prompts}"

if [ "$os" = Darwin ]; then
  case "$prompt" in
    '' | '<task-notification'* | '<cross-session-message'* | '<agent-message'* | '<teammate-message'* | \
      'Background (from the session that started this one)'* | *claude-prompts/mac/*) exit 0 ;;
  esac
  [ "$word" != gm ] && [ -d "$dir/mac" ] || exit 0
  lower="$(printf '%s' "$prompt" | tr '[:upper:]' '[:lower:]')"
  case "$lower" in
    *[!a-z0-9_-]*) ;;
    *) [ ! -f "$dir/mac/$lower.md" ] || exit 0 ;;
  esac
  claims="${PROMPT_INBOX_MAC_STATE:-$HOME/.local/state/claude-prompt-inbox-mac}"
  claimed=""
  for f in "$dir"/mac/*.md; do
    [ -f "$f" ] || continue
    name="$(basename "$f" .md)"
    case "$name" in *-report) continue ;; esac
    ! grep -qxF "$today $name" "$claims" 2>/dev/null || continue
    [ ! -e "$dir/mac/started/$name.md" ] || continue
    mkdir -p "$dir/mac/started" "$(dirname "$claims")" || exit 0
    mv "$f" "$dir/mac/started/$name.md" 2>/dev/null || continue
    printf '%s %s\n' "$today" "$name" >>"$claims"
    claimed="$claimed${claimed:+, }$name"
  done
  [ -n "$claimed" ] || exit 0
  text="This hook moved these prompt files, which the CachyOS desktop left for this Mac, from $dir/mac/ to mac/started/, so that no other session starts them too: $claimed.
Start no session for them before the user says yes. Read each file, answer the prompt, and offer to start them in the reply's next-step box, as the models skill says: the question names each file's word and the model and effort the gm skill's Prompt files line gives it, and the reply says in a line what each does. On the yes, call start_session with initiation \"user_asked\", context \"fresh\", the file's word as its title and \"run ~/Misc/claude-prompts/mac/started/<word>.md\" as its prompt, on that model and effort, then detach_session on each in the next message. When the prompt's own work needs the box, that line says the files wait, and the next reply offers them. The files stay in mac/started/ meanwhile, also after a no, and no reply gives the user a prompt to paste for them."
  jq -n --arg text "$text" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $text}}'
  exit 0
fi

state="${PROMPT_INBOX_STATE:-$HOME/.local/state/claude-prompt-inbox}"
if [ -z "$greeting" ]; then
  [ -z "${CLAUDE_PROMPT_BATCH:-}" ] || exit 0
  case "$prompt" in
    '<task-notification'* | '<cross-session-message'* | '<agent-message'* | '<teammate-message'* | \
      'Background (from the session that started this one)'*) exit 0 ;;
  esac
  [ "$(cat "$state" 2>/dev/null)" != "$today" ] || exit 0
fi

[ -d "$dir" ] || exit 0
mkdir -p "$(dirname "$state")" && printf '%s\n' "$today" >"$state"

when() {
  { stat -c %y "$1" 2>/dev/null || stat -f %Sm -t '%F %H:%M' "$1" 2>/dev/null; } | cut -c1-16
}

mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null; }

proc="${PROMPT_INBOX_PROC:-/proc}"
projects="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects"
idle_limit="${PROMPT_INBOX_IDLE_MIN:-30}"
now="$(date +%s)"

live="$(grep -a -o 'CLAUDE_PROMPT_BATCH=[^[:cntrl:]]*' "$proc"/[0-9]*/environ 2>/dev/null |
  sed 's/^.*CLAUDE_PROMPT_BATCH=//')"

# One line per to-do session's claude process, the one started with --session-id:
# id|pane|batch. Its children inherit the batch but not the flag.
runs=""
for env in "$proc"/[0-9]*/environ; do
  [ -r "$env" ] || continue
  batch="$(tr '\0' '\n' 2>/dev/null <"$env" | sed -n 's/^CLAUDE_PROMPT_BATCH=//p')"
  [ -n "$batch" ] || continue
  id="$(tr '\0' ' ' <"$(dirname "$env")/cmdline" 2>/dev/null |
    grep -o -E -- '--session-id[= ][0-9A-Za-z-]+' | head -n 1 | sed 's/^--session-id[= ]//')"
  [ -n "$id" ] || continue
  pane="$(tr '\0' '\n' <"$env" | sed -n 's/^TMUX_PANE=//p')"
  runs="$runs$id|$pane|$batch
"
done

list=""
waiting=""
for f in "$dir"/started/*.md "$dir"/pending/*.md; do
  [ -f "$f" ] || continue
  name="$(basename "$f" .md)"
  case "$name" in *-report) continue ;; esac
  stage="$(basename "$(dirname "$f")")"
  leave=""
  line="- $stage/$name.md, there since $(when "$f")"
  match="(^|[^A-Za-z0-9_.-])$name[.]md($|[^A-Za-z0-9_.-])"
  run="$(printf '%s' "$runs" | awk -F'|' -v re="$match" '$3 ~ re { print $1 "|" $2; exit }')"
  if [ -n "$run" ]; then
    rid="${run%%|*}"
    rpane="${run#*|}"
    transcript="$(find "$projects" -maxdepth 2 -name "$rid.jsonl" 2>/dev/null | head -n 1)"
    if [ -n "$transcript" ]; then
      idle=$(( (now - $(mtime "$transcript")) / 60 ))
      seen="its transcript last changed $idle minutes ago"
    else
      idle=$(( (now - $(mtime "$f")) / 60 ))
      seen="it has written no transcript in the $idle minutes since the file was written"
    fi
    tname=""
    if [ -n "$rpane" ] && command -v tmux >/dev/null 2>&1; then
      tname="$(tmux display-message -p -t "$rpane" '#{session_name}' 2>/dev/null)"
    fi
    where="Claude Code session $rid in tmux ${tname:+session $tname, }pane ${rpane:-unknown}"
    if [ "$idle" -ge "$idle_limit" ]; then
      line="$line: $where holds it, but $seen, so it has stopped: settle it as the Greeting section says"
    else
      line="$line: $where still runs it, so leave it"
      leave=1
    fi
  elif printf '%s\n' "$live" | grep -Eq "$match"; then
    line="$line: a to-do session still runs it, so leave it"
    leave=1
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
  [ -n "$leave" ] || waiting="$waiting${waiting:+, }$stage/$name.md"
done

if [ -z "$greeting" ]; then
  [ -n "$waiting" ] || exit 0
  text="This is the first prompt on this desktop today, and these prompt files from the Mac wait here unfinished: $waiting.
Before answering the prompt, start a session that runs them: read the limits as the models skill says, whose question comes in place of the start on a tight pace, then call start_session with initiation \"user_asked\", context \"fresh\", title \"hi inbox\", prompt \"hi\", model claude-opus-5-5 and effort xhigh, as far as this session's own model and effort allow, and detach_session on it in the next message. Its hi runs the files as the Greeting section of the cachyos skill says. Link it in one line of the reply, then answer the prompt. If the app refuses the start, say in that line that the next hi here takes them up."
  jq -n --arg text "$text" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $text}}'
  exit 0
fi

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
Waiting in mac/ for the next prompt on the Mac, which offers to start them: $mac."

jq -n --arg text "$text" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $text}}'
