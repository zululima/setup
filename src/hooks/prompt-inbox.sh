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
# A to-do session whose transcript has logged no turn for PROMPT_INBOX_IDLE_MIN
# minutes (default 30) is called stopped, with its tmux pane, since one that
# ended its turn with a file left waits for input nobody types. Claude Code keeps
# adding lines with no time, such as the title, to an idle session's transcript,
# so its last turn is its last line with a time, never the file's own time.
# The day's first other prompt on Linux, outside a to-do session, gets the same
# check, and when a file waits that no session runs, the session is told to
# start a session whose prompt is hi. Each later prompt a person typed there
# tells the session of the files it has not heard of yet, so it offers that
# start, unless a session was told to offer the file that day already.
# PROMPT_INBOX_STATE names the file that holds the day of the last check; its
# -told file names the files each session heard of, its -offered file the day,
# time and name of each offer, and its -taken file the files each greeted
# session took up, which no other session starts while it runs.
# On the Mac, a prompt a person typed moves each file waiting directly in mac/ to
# mac/started/, so that one session alone claims it, and tells the session to
# offer a session that runs it. gm, which starts them itself, and a prompt that
# runs one of them are let through, and PROMPT_INBOX_MAC_STATE records each file
# claimed, so a file put back into mac/ waits for the next day.
# Wherever it lists a file, gm included, it also says what the user typed in the
# session that wrote the file since it was written, and the question each prompt
# answered, so an idea dropped on one computer is not started on the other. It
# finds that session in the transcripts, which the two computers share.

set -u

os="${PROMPT_INBOX_OS:-$(uname)}"
case "$os" in Linux | Darwin) ;; *) exit 0 ;; esac
command -v jq >/dev/null 2>&1 || exit 0
# The desktop app puts a system-reminder block in front of the first prompt of a No folder session.
input="$(cat)"
prompt="$(printf '%s' "$input" | jq -r '.prompt // "" | gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "")
  | gsub("^\\s+|\\s+$"; "")' 2>/dev/null)"
sid="$(printf '%s' "$input" | jq -r '.session_id // "" | gsub("[^A-Za-z0-9_-]"; "")' 2>/dev/null)"
word="$(printf '%s' "$prompt" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z')"
greeting=""
if printf '%s' "$word" | grep -Eqx 'hi+|hey+|hello+|hei+|moi+|moro+|morjens|moikka|heippa|terve' &&
  [ "${#prompt}" -le 20 ]; then
  greeting=1
fi
today="$(date +%F)"
now="$(date +%s)"
dir="${CLAUDE_PROMPTS_DIR:-$HOME/Misc/claude-prompts}"
projects="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects"
here="$(cd "$(dirname "$0")" && pwd)"

mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null; }

# since_written <mac|pending> <file>...: one line per file, as the header says.
# The archive-files mod can rewrite a path in a file after its writer's last
# turn, so the search goes back two days past the file's own time.
since_written() {
  local box="$1" tmp oldest f name p limit t writer id since said
  shift
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/prompt-inbox.XXXXXX" 2>/dev/null)" || return 0
  oldest="$(for f in "$@"; do mtime "$f"; done | sort -n | head -n 1)"
  for f in "$@"; do printf 'claude-prompts/%s/%s\n' "$box" "$(basename "$f")"; done >"$tmp/names"
  find "$projects" -maxdepth 2 -name '*.jsonl' -mtime "-$(((now - ${oldest:-now}) / 86400 + 3))" \
    -print0 >"$tmp/transcripts" 2>/dev/null
  # perl, since the grep of macOS takes 10 times as long and the hook has 10 seconds in settings.json.
  LC_ALL=C xargs -0 -P 8 -n 4 perl -e 'open F, shift; chomp(@n = <F>); undef $/;
    for $f (@ARGV) { open T, "<:raw", $f or next; $s = <T>; print "$f\n" if grep { index($s, $_) >= 0 } @n }' \
    "$tmp/names" <"$tmp/transcripts" >"$tmp/hits" 2>/dev/null
  for f in "$@"; do
    name="$(basename "$f" .md)"
    p="claude-prompts/$box/$name.md"
    limit="$(($(mtime "$f") + 60))"
    writer="$(while IFS= read -r t; do
      LC_ALL=C perl -ne 'BEGIN { $p = shift } print if index($_, $p) >= 0' "$p" "$t" |
        jq -rs --arg p "$p" --argjson limit "$limit" --arg id "$(basename "$t" .jsonl)" '
        [.[] | select(.type == "assistant") | (.timestamp | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601) as $t
          | .message.content[]? | select(.type == "tool_use" and (.input | tostring | contains($p)))
          | {$t, wrote: (.name == "Write" and (.input.file_path // "" | endswith($p)))} | select(.t <= $limit)]
        | select(length > 0) | "\([.[] | select(.wrote) | .t] | last // 0) \(.[0].t) \($id)"' 2>/dev/null
    done <"$tmp/hits" | sort -k1,1n -k2,2n | tail -n 1)"
    if [ -z "$writer" ]; then
      printf -- '- %s: no transcript here shows which session wrote it.\n' "$name"
      continue
    fi
    id="${writer##* }"
    since="${writer#* }"
    since="${since%% *}"
    said="$(PROMPT_LOG_SESSION="$id" "$here/prompt-log.sh" turns 2>/dev/null | jq -rs --argjson since "$since" '
      def cut($n): gsub("\\s+"; " ") | if length > $n then .[:$n] + "..." else . end;
      def asked: (.reply // .recap // "") | split("\n\n") | map(select(test("\\S")))
        | (map(select(test("[?]\\s*$"))) | last) // last // "" | cut(240);
      . as $all | [range(0; length) | select($all[.].start > $since)
        | "\"\($all[.].prompt | cut(200))\"" + (if . > 0 then " in answer to \"\($all[. - 1] | asked)\"" else "" end)]
      | if length > 12 then .[:12] + ["and \(length - 12) more"] else . end | join("; ")' 2>/dev/null)"
    printf -- '- %s: session %s wrote it, and since then the user typed there %s.\n' "$name" "$id" "${said:-nothing}"
  done
  rm -rf "$tmp"
}

dropped="Before you offer, start or run one, read those answers and look with the recall skill for the user's later words on its idea. One whose idea the user has declined, put off or dropped since is withdrawn as ~/.claude/on-demand/other-machine.md says, never offered, started or run."

if [ "$os" = Darwin ]; then
  case "$prompt" in
    '' | '<task-notification'* | '<cross-session-message'* | '<agent-message'* | '<teammate-message'* | \
      'Background (from the session that started this one)'* | *claude-prompts/mac/*) exit 0 ;;
  esac
  [ -d "$dir/mac" ] || exit 0
  if [ "$word" = gm ]; then
    files=()
    for f in "$dir"/mac/*.md "$dir"/mac/started/*.md; do
      case "$f" in *-report.md) continue ;; esac
      [ ! -f "$f" ] || files+=("$f")
    done
    [ "${#files[@]}" -gt 0 ] || exit 0
    text="Prompt files from the CachyOS desktop wait in $dir/mac/ or mac/started/:
$(since_written mac "${files[@]}")
$dropped"
    jq -n --arg text "$text" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $text}}'
    exit 0
  fi
  lower="$(printf '%s' "$prompt" | tr '[:upper:]' '[:lower:]')"
  case "$lower" in
    *[!a-z0-9_-]*) ;;
    *) [ ! -f "$dir/mac/$lower.md" ] || exit 0 ;;
  esac
  claims="${PROMPT_INBOX_MAC_STATE:-$HOME/.local/state/claude-prompt-inbox-mac}"
  claimed=""
  files=()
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
    files+=("$dir/mac/started/$name.md")
  done
  [ -n "$claimed" ] || exit 0
  text="This hook moved these prompt files, which the CachyOS desktop left for this Mac, from $dir/mac/ to mac/started/, so that no other session starts them too: $claimed.
$(since_written mac "${files[@]}")
$dropped
Start no session for them before the user says yes. Read each file, answer the prompt, and offer to start them in the reply's next-step box, as the models skill says: the question names each file's word and the model and effort its first line names, such as model: opus effort: xhigh, else those of the models skill's row for its task, and the reply says in a line what each does. On the yes, call start_session with initiation \"user_asked\", context \"fresh\", the file's word as its title and \"run ~/Misc/claude-prompts/mac/started/<word>.md\" as its prompt, on that model and effort, then detach_session on each in the next message. The offer is the box's question in this reply, its first button the yes, also when the prompt's own work has a question, which waits for the reply after that answer. No reply names a file as waiting in a line of its text, and a later reply names one only from a listing of mac/ and mac/started/ made in that turn. The files stay in mac/started/ until the answer, a no withdraws them, and no reply gives the user a prompt to paste for them."
  jq -n --arg text "$text" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $text}}'
  exit 0
fi

state="${PROMPT_INBOX_STATE:-$HOME/.local/state/claude-prompt-inbox}"
told="$state-told"
taken="$state-taken"
offers="$state-offered"
first=""
if [ -z "$greeting" ]; then
  [ -z "${CLAUDE_PROMPT_BATCH:-}" ] || exit 0
  case "$prompt" in
    '' | '<task-notification'* | '<cross-session-message'* | '<agent-message'* | '<teammate-message'* | \
      'Background (from the session that started this one)'*) exit 0 ;;
  esac
  [ "$(cat "$state" 2>/dev/null)" = "$today" ] || first=1
fi

[ -d "$dir" ] || exit 0
mkdir -p "$(dirname "$state")" || exit 0
[ -z "$greeting$first" ] || printf '%s\n' "$today" >"$state"

# offered <stage/word.md>: a session offered the file today, after it was last written.
offered() {
  awk -v f="$1" -v day="$today" -v written="$(mtime "$dir/$1")" \
    '$1 == day && $2 >= written + 0 && $3 == f { hit = 1 } END { exit !hit }' "$offers" 2>/dev/null
}

heard() { grep -qxF "$sid $1" "$told" 2>/dev/null || offered "$1"; }

if [ -z "$greeting$first" ]; then
  new=""
  for f in "$dir"/started/*.md "$dir"/pending/*.md; do
    [ -f "$f" ] || continue
    case "$f" in *-report.md) continue ;; esac
    heard "$(basename "$(dirname "$f")")/$(basename "$f")" || { new=1; break; }
  done
  [ -n "$new" ] || exit 0
fi

when() {
  { stat -c %y "$1" 2>/dev/null || stat -f %Sm -t '%F %H:%M' "$1" 2>/dev/null; } | cut -c1-16
}

last_turn() {
  tail -n 2000 "$1" 2>/dev/null | jq -r 'objects | .timestamp // empty' 2>/dev/null | tail -n 1 |
    jq -R 'sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601' 2>/dev/null
}

proc="${PROMPT_INBOX_PROC:-/proc}"
idle_limit="${PROMPT_INBOX_IDLE_MIN:-30}"

# taker <stage/word.md>: another session that took the file up at a greeting
# and has logged a turn within the idle limit.
taker() {
  local s t at
  awk -v f="$1" -v me="$sid" '$2 == f && $1 != me { print $1 }' "$taken" 2>/dev/null | sort -u |
    while IFS= read -r s; do
      t="$(find "$projects" -maxdepth 2 -name "$s.jsonl" 2>/dev/null | head -n 1)"
      [ -n "$t" ] || continue
      at="$(last_turn "$t")"
      [ $(((now - ${at:-0}) / 60)) -ge "$idle_limit" ] || { printf '%s\n' "$s"; break; }
    done
}

record() {
  [ -n "$sid" ] && [ "${#files[@]}" -gt 0 ] || return 0
  for f in "${files[@]}"; do printf '%s %s/%s\n' "$sid" "$(basename "$(dirname "$f")")" "$(basename "$f")"; done >>"$1"
}

live="$(grep -a -o 'CLAUDE_PROMPT_BATCH=[^[:cntrl:]]*' "$proc"/[0-9]*/environ 2>/dev/null |
  sed 's/^.*CLAUDE_PROMPT_BATCH=//')"

# One line per to-do session's claude process, the one started with --session-id:
# id|pane|batch. Its children inherit the batch but not the flag.
runs=""
while IFS= read -r env; do
  batch="$(tr '\0' '\n' 2>/dev/null <"$env" | sed -n 's/^CLAUDE_PROMPT_BATCH=//p')"
  [ -n "$batch" ] || continue
  id="$(tr '\0' ' ' <"$(dirname "$env")/cmdline" 2>/dev/null |
    grep -o -E -- '--session-id[= ][0-9A-Za-z-]+' | head -n 1 | sed 's/^--session-id[= ]//')"
  [ -n "$id" ] || continue
  pane="$(tr '\0' '\n' <"$env" | sed -n 's/^TMUX_PANE=//p')"
  runs="$runs$id|$pane|$batch
"
done < <(grep -l -a 'CLAUDE_PROMPT_BATCH=' "$proc"/[0-9]*/environ 2>/dev/null)

list=""
waiting=""
files=()
for f in "$dir"/started/*.md "$dir"/pending/*.md; do
  [ -f "$f" ] || continue
  name="$(basename "$f" .md)"
  case "$name" in *-report) continue ;; esac
  stage="$(basename "$(dirname "$f")")"
  [ -n "$greeting$first" ] || ! offered "$stage/$name.md" || continue
  leave=""
  line="- $stage/$name.md, there since $(when "$f")"
  match="(^|[^A-Za-z0-9_.-])$name[.]md($|[^A-Za-z0-9_.-])"
  run="$(printf '%s' "$runs" | awk -F'|' -v re="$match" '$3 ~ re { print $1 "|" $2; exit }')"
  if [ -n "$run" ]; then
    rid="${run%%|*}"
    rpane="${run#*|}"
    transcript="$(find "$projects" -maxdepth 2 -name "$rid.jsonl" 2>/dev/null | head -n 1)"
    if [ -n "$transcript" ]; then
      at="$(last_turn "$transcript")"
      idle=$(( (now - ${at:-$(mtime "$transcript")}) / 60 ))
      seen="its last turn was $idle minutes ago"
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
  elif holder="$(taker "$stage/$name.md")" && [ -n "$holder" ]; then
    line="$line: session $holder took it up at a greeting and still runs it, so leave it"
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
  [ -n "$leave" ] || { waiting="$waiting${waiting:+, }$stage/$name.md"; files+=("$f"); }
done

start="call start_session with initiation \"user_asked\", context \"fresh\", title \"hi inbox\", prompt \"hi\", model claude-opus-5-6 and effort xhigh, as far as this session's own model and effort allow, and detach_session on it in the next message. Its hi runs the files as the Greeting section of the cachyos skill says."

if [ -z "$greeting" ]; then
  [ -n "$waiting" ] || exit 0
  if [ -z "$first" ]; then
    new=""
    for f in "${files[@]}"; do heard "$(basename "$(dirname "$f")")/$(basename "$f")" || new=1; done
    [ -n "$new" ] || exit 0
    record "$told"
    for f in "${files[@]}"; do printf '%s %s %s/%s\n' "$today" "$now" "$(basename "$(dirname "$f")")" "$(basename "$f")"; done >>"$offers"
    text="These prompt files from the Mac are not done yet, and the hook has not told this session of all of them before:
${list}What the user typed on the Mac since each was written:
$(since_written pending "${files[@]}")
$dropped
Start no session for them before the user says yes. Read each file that no session runs and its report, answer the prompt, and offer in the reply's next-step box to start a session that runs them: the question names each file's word, and the reply says in a line what each does and where its report stopped. On the yes, read the limits as the models skill says, then $start The offer is the box's question in this reply, its first button the yes, also when the prompt's own work has a question, which waits for the reply after that answer. A no withdraws them as ~/.claude/on-demand/other-machine.md says."
  else
    record "$told"
    text="This is the first prompt on this desktop today, and these prompt files from the Mac wait here unfinished: $waiting.
Before answering the prompt, start a session that runs them: read the limits as the models skill says, whose question comes in place of the start on a tight pace, then $start Link it in one line of the reply, then answer the prompt. If the app refuses the start, say in that line that the next hi here takes them up."
  fi
  jq -n --arg text "$text" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $text}}'
  exit 0
fi

record "$told"
record "$taken"

mac=""
for f in "$dir"/mac/*.md; do
  [ -f "$f" ] || continue
  mac="$mac${mac:+, }$(basename "$f" .md)"
done

if [ -n "$list" ]; then
  text="The user greeted this desktop. These prompt files from the Mac are not done yet:
${list}Before answering the greeting, run them as the Greeting section of the cachyos skill says."
  [ "${#files[@]}" -eq 0 ] || text="$text
What the user typed on the Mac since each was written:
$(since_written pending "${files[@]}")
$dropped"
else
  text="The user greeted this desktop, and no prompt file from the Mac waits here unfinished. Say so in one line."
fi
[ -z "$mac" ] || text="$text
Waiting in mac/ for the next prompt on the Mac, which offers to start them: $mac."

jq -n --arg text "$text" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $text}}'
