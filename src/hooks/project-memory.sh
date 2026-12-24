#!/usr/bin/env bash

# Claude Code hook for PreToolUse on Read, Edit, Write, MultiEdit, NotebookEdit
# and Bash, and for SessionStart after a compaction or a clear. A session loads
# the memory index of the folder it started in alone, so one that started
# elsewhere gets the MEMORY.md of a project under ~/Projects at its first call
# that names a path there, or for Bash runs inside one. An edit of a file under
# ~/.claude that the setup checkout's sync.sh mirrors counts as the project
# setup. A read or a command gets the index as context, and an edit is refused
# once with the index as the reason, so the notes it points to are read before
# the first change. An index comes once per session and project, and again
# after a compaction or a clear, unless the transcript read it since the last
# compaction. One past 9,600 characters, more than hook output shows in full,
# has its longer lines cut to the widest that fits and is named to read in full
# before work there, since a cut line can lose the words that say when its note
# applies. When lines cut to 90 characters do not fit either, it is only named.

set -u

command -v jq >/dev/null 2>&1 || exit 0
config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
projects="$HOME/Projects"
input="$(cat 2>/dev/null)"
sep=$'\037'
IFS="$sep" read -r event tool session agent source transcript cwd < <(
  jq -r '[.hook_event_name, .tool_name, .session_id, .agent_id, .source, .transcript_path, .cwd]
    | map(. // "" | tostring | gsub("[\u001f\n]"; " ")) | join("\u001f")' <<<"$input" 2>/dev/null
)
[ -n "${session:-}" ] || exit 0

cache="$HOME/Library/Caches"
[ -d "$cache" ] || cache="${XDG_CACHE_HOME:-$HOME/.cache}"
state_dir="${PROJECT_MEMORY_STATE_DIR:-$cache/claude-project-memory}"
mkdir -p "$state_dir" 2>/dev/null || exit 0
state="$state_dir/$session${agent:+-$agent}"

case "$event" in
  SessionStart)
    case "$source" in compact|clear) rm -f "$state" ;; esac
    find "$state_dir" -type f -mtime +14 -exec rm -f {} + 2>/dev/null
    exit 0
    ;;
  PreToolUse) ;;
  *) exit 0 ;;
esac

edit=""
case "$tool" in
  Read) field=.tool_input.file_path ;;
  Edit|Write|MultiEdit) field=.tool_input.file_path; edit=1 ;;
  NotebookEdit) field=.tool_input.notebook_path; edit=1 ;;
  Bash) field=.tool_input.command ;;
  *) exit 0 ;;
esac
subject="$(jq -r "$field // empty" <<<"$input" 2>/dev/null)"
[ "$tool" = Bash ] || cwd=""

names=""
add() {
  [ -d "$projects/$1" ] || return
  case " $names " in *" $1 "*) ;; *) names="$names $1" ;; esac
}
case "$subject $cwd" in
  *Projects/*)
    home_re="$(printf '%s' "$HOME" | sed 's/[][\.*^$+?(){}|]/\\&/g')"
    while IFS= read -r m; do
      p="${m##*/Projects/}"
      [ -d "$projects/$p" ] || p="${p%.}"
      case "$p" in .|..|'') continue ;; esac
      add "$p"
    done < <(printf '%s\n' "$subject" | grep -oE "(~|\\\$HOME|\\\$\{HOME\}|$home_re)/Projects/[A-Za-z0-9._-]+")
    case "$cwd/" in
      "$projects"/?*/*) p="${cwd#"$projects"/}"; add "${p%%/*}" ;;
    esac
    ;;
esac
sync="$projects/setup/src/sync.sh"
[ -f "$sync" ] || sync="$projects/setup/sync.sh"
if [ -n "$edit" ] && [ -f "$sync" ]; then
  case "$subject" in
    "$config"/*)
      awk '/^mirrored=\(/ { on = 1; next } on && /^\)/ { exit } on { print $1 }' "$sync" |
        grep -qxF -- "${subject#"$config"/}" && add setup
      ;;
  esac
fi
[ -n "$names" ] || exit 0

start=""
[ -f "$transcript" ] && start="$(head -n 50 "$transcript" | jq -r 'select(.cwd) | .cwd' 2>/dev/null | head -n 1)"
[ -n "$start" ] || start="$(jq -r '.cwd // empty' <<<"$input" 2>/dev/null)"
own="$transcript"
[ -n "$agent" ] && own="${transcript%.jsonl}/subagents/agent-$agent.jsonl"

body=""
late=""
for p in $names; do
  grep -qxF -- "$p" "$state" 2>/dev/null && continue
  case "$start/" in "$projects/$p/"*) continue ;; esac
  key="$(printf '%s' "$projects/$p" | sed 's/[^A-Za-z0-9]/-/g')"
  index="$config/projects/$key/memory/MEMORY.md"
  [ -s "$index" ] || continue
  printf '%s\n' "$p" >>"$state"
  if [ -f "$own" ] && "$(dirname "$0")/transcript-lines.sh" "$own" '"subtype":"compact_boundary"' \
    "$key/memory/MEMORY.md" | awk -v k="$key/memory/MEMORY.md" '
    index($0, "\"subtype\":\"compact_boundary\"") { seen = 0 }
    index($0, k) { seen = 1 }
    END { exit !seen }'; then
    continue
  fi
  shown="$index"
  case "$index" in "$HOME"/*) shown="~${index#"$HOME"}" ;; esac
  text="$(cat "$index")"
  chunk="The memory index of ~/Projects/$p, $shown:"$'\n\n'"$text"
  width=400
  while [ $(( ${#body} + ${#chunk} )) -gt 9600 ] && [ "$width" -ge 90 ]; do
    chunk="The memory index of ~/Projects/$p, $shown, each line past $width characters cut short, so read the file in full before work in this project:"$'\n\n'"$(
      LC_ALL=C awk -v w="$width" 'length($0) > w {
          link = index($0, "):") + 1
          cut = substr($0, 1, w - 4)
          sub(/ [^ ]*$/, "", cut)
          $0 = (length(cut) > link ? cut : substr($0, 1, link)) " ..."
        }
        { print }' <<<"$text")"
    width=$((width - 10))
  done
  if [ $(( ${#body} + ${#chunk} )) -le 9600 ]; then
    body="$body${body:+$'\n\n'}$chunk"
  else
    late="$late${late:+, }$shown"
  fi
done
[ -n "$body$late" ] || exit 0
[ -n "$late" ] && body="$body${body:+$'\n\n'}Too long to show here, so read in full before going on: $late."

if [ -n "$edit" ]; then
  jq -n --arg r "This edit waits once: it is the session's first in a project whose memory the session did not load at its start. Open the note behind each index line that bears on the work and follow it, then make the edit again."$'\n\n'"$body" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
else
  jq -n --arg c "This call works in a project whose memory the session did not load at its start. Before a step that an index line names, open the note behind it and follow it."$'\n\n'"$body" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", additionalContext: $c}}'
fi
