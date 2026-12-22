#!/usr/bin/env bash

# Claude Code hook for SessionStart, UserPromptSubmit, PreToolUse, PostToolBatch
# and Stop. A rule that matters only around one tool, command, kind of prompt or
# kind of session lives in a file of ~/.claude/on-demand/ instead of CLAUDE.md or
# rules/, which load into every session. The file's frontmatter names its
# triggers, one per line, with " :: " between the fields:
#
#   trigger: start :: <regex>                     on "cwd=<dir> os=<uname> source=<how>"
#   trigger: prompt :: <regex>                    anywhere in the prompt
#   trigger: prompt-words :: <word regex> :: <n>  n words of the prompt, each matched whole
#   trigger: tool :: <tool regex> :: <input regex> :: context|block
#   trigger: reply-words :: <word regex> :: <n>   n words of what the turn wrote
#
# Regexes are extended and case-insensitive, and the tool's input is matched as
# compact JSON. The first trigger of a file that fires in a session adds the
# file, frontmatter left out, to the context: at the start, with the prompt or
# with the tool's result. A block trigger refuses that one call with the file
# as the reason, for a rule the call must already follow, and a reply trigger
# sends the turn back once with it, its words counted outside paths and web
# addresses, so a file in ~/Downloads is no word of the reply. The desktop app
# draws the reply buttons from the turn's last message, so a turn sent back
# writes its closing message again whole, and one whose question is gone from
# the end after that goes back once more. A file comes once per session, and
# again after a compaction or a clear. Hook output over 10,000 characters reaches
# Claude only as a preview, so a file that does not fit beside the others is
# named for Claude to read instead. At a start other than after a compaction,
# such a file waits for the first prompt's hook, which comes before Claude
# acts, unless it is too long to fit even alone.
#
# A prompt that a hook holds back, as safeguard-flag-suggest.sh does, takes the
# files that came with it along, so those come again with the next prompt.
#
# A refused edit does not stop the other calls of its message, so a test run or
# build sent beside it would run on the files as they were. The first such run is
# refused too, unless PostToolBatch has said that the message's calls are done.
#
# A task notification comes in as a prompt but fires no prompt trigger: no one
# typed its tags, the path of its output file or the result it relays.

set -u

command -v jq >/dev/null 2>&1 || exit 0
config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
dir="$config/on-demand"
[ -d "$dir" ] || exit 0
input="$(cat 2>/dev/null)"
field() { printf '%s' "$input" | jq -r "$1 // empty" 2>/dev/null; }
event="$(field .hook_event_name)"
session="$(field .session_id)"
[ -n "$session" ] || exit 0
agent="$(field .agent_id)"

cache="$HOME/Library/Caches"
[ -d "$cache" ] || cache="${XDG_CACHE_HOME:-$HOME/.cache}"
state_dir="${ON_DEMAND_STATE_DIR:-$cache/claude-on-demand}"
mkdir -p "$state_dir" 2>/dev/null || exit 0
state="$state_dir/$session${agent:+-$agent}"

asks() {
  printf '%s\n' "$1" | awk 'NF { last = $0 } END { exit last !~ /[?][[:space:]*_]*$/ }'
}

tool=""
can_wait=""
# A command that tests, builds or runs a script, bare or after a wrapper.
runs='(^|[;&|(]|(^|[[:space:]])(do|then|else|npx|nice|time|env|exec)[[:space:]])[[:space:]]*'
runs+='([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*([^[:space:];&|()<>"]*/)?'
runs+='(playwright|vitest|jest|pytest|tsc|eslint|xcodebuild|soffice|swiftc|gradlew?|ninja|make|cargo'
runs+='|(npm|pnpm|yarn|bun)[[:space:]]+(run|test|t)|(go|swift|docker|cmake)[[:space:]]+(build|test|run|vet|--build)'
runs+='|node[[:space:]]+--(test|check)'
runs+='|(bash|sh|zsh|node|python3?)[[:space:]]+(-[[:alnum:]]+[[:space:]]+)*"?[^-[:space:]][^[:space:]]*\.(sh|[cm]?js|ts|py))([[:space:]"]|$)'
case "$event" in
  SessionStart)
    source="$(field .source)"
    case "$source" in compact|clear) rm -f "$state" "$state.next" "$state.prompt" ;; esac
    [ "$source" = compact ] || can_wait=1
    find "$state_dir" -type f -mtime +14 -exec rm -f {} + 2>/dev/null
    kinds="start"
    subject="cwd=$(field .cwd) os=${ON_DEMAND_OS:-$(uname)} source=${source:-startup}"
    ;;
  UserPromptSubmit)
    kinds="prompt prompt-words"
    subject="$(field .prompt)"
    case "$subject" in '<task-notification>'*) kinds="" ;; esac
    if [ -s "$state.prompt" ] && tail -n 20 "$(field .transcript_path)" 2>/dev/null | jq -Rn -e '
      [inputs | fromjson? | select(.type == "user" or .type == "assistant" or .type == "system") | .content] | last
      | strings | startswith("UserPromptSubmit operation blocked by hook:")' >/dev/null 2>&1; then
      cat "$state.prompt" >> "$state.next"
      grep -vxFf "$state.prompt" "$state" > "$state.kept" 2>/dev/null
      mv -f "$state.kept" "$state"
    fi
    rm -f "$state.prompt" "$state.refused"
    ;;
  PreToolUse)
    kinds="tool"
    tool="$(field .tool_name)"
    subject="$(printf '%s' "$input" | jq -c '.tool_input // {}' 2>/dev/null)"
    if [ "$tool" = Bash ] && [ -f "$state.refused" ]; then
      command="$(field .tool_input.command)"
      if printf '%s\n' "${command%%<<*}" | grep -Eq -- "$runs"; then
        rm -f "$state.refused"
        jq -n '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: "Refused by ~/.claude/hooks/on-demand.sh: the edit sent before this call in the same message was refused, so this run would test or build the files as they were. Make the edit first, then run this after && in the same Bash call or in the next message. A run that does not need the edit goes through when sent again."}}'
        exit 0
      fi
    fi
    ;;
  Stop)
    subject="$(field .last_assistant_message)"
    if [ "$(field .stop_hook_active)" = true ]; then
      [ -f "$state.asked" ] || exit 0
      rm -f "$state.asked"
      asks "$subject" && exit 0
      printf '%s\n' "The closing message before this one ended with a question to the user, and the turn's last message now does not, so the app draws no reply buttons. Write that closing message again in full, with what changed since, as the turn's last message, its question alone on the last line. A question answered since then stays out." >&2
      exit 2
    fi
    rm -f "$state.asked"
    kinds="reply-words"
    ;;
  PostToolBatch) rm -f "$state.refused"; exit 0 ;;
  *) exit 0 ;;
esac

triggers="$(awk '
  FNR == 1 { fm = ($0 == "---"); name = FILENAME; sub(/.*\//, "", name); next }
  fm && $0 == "---" { fm = 0; next }
  fm && /^trigger: / { line = substr($0, 10); gsub(/ :: /, "\t", line); print name "\t" line }
' "$dir"/*.md 2>/dev/null)"
[ -n "$triggers" ] || exit 0

shopt -s nocasematch
words() {
  printf '%s' "$2" | LC_ALL=C tr -s '[:space:][:punct:]' '\n' | grep -Eicx -- "$1" 2>/dev/null
}
prose() {
  printf '%s\n' "$1" | LC_ALL=C sed -E 's#https?://[^[:space:])>"`]*# #g; s#(^|[^[:alnum:]])(~|[$]HOME)?/[^[:space:])>"`]*# #g'
}
turn_text=""
turn_read=""
written() {
  [ -n "$turn_read" ] && return
  turn_read=1
  local transcript
  transcript="$(field .transcript_path)"
  [ -f "$transcript" ] || return
  turn_text="$(jq -rs '
    (map(.type == "user" and (.isMeta | not)
         and ((.message.content | type) == "string"
              or ([.message.content[]? | .type] | index("tool_result") | not)))
     | rindex(true)) as $p
    | .[($p // 0):][] | select(.type == "assistant") | .message.content[]?
    | if .type == "tool_use" and (.name == "Write" or .name == "Edit" or .name == "MultiEdit") then
        (.input.content // .input.new_string // ([.input.edits[]?.new_string] | join("\n")))
      elif .type == "tool_use" and .name == "Bash" and ((.input.command // "") | test("<<")) then
        .input.command
      else empty end
  ' "$transcript" 2>/dev/null)"
}

picked=""
blocking=""
while IFS=$'\t' read -r name kind a b c; do
  case " $kinds " in *" $kind "*) ;; *) continue ;; esac
  case " $picked " in *" $name "*) continue ;; esac
  grep -qxF -- "$name" "$state" 2>/dev/null && continue
  case "$kind" in
    start|prompt)
      [[ $subject =~ $a ]] || continue
      ;;
    prompt-words)
      [ "$(words "$a" "$subject")" -ge "${b:-1}" ] || continue
      ;;
    reply-words)
      if [ "$(words "$a" "$(prose "$subject")")" -lt "${b:-1}" ]; then
        written
        [ "$(words "$a" "$(prose "$subject"$'\n'"$turn_text")")" -ge "${b:-1}" ] || continue
      fi
      ;;
    tool)
      [[ $tool =~ $a ]] || continue
      [[ $subject =~ ${b:-.} ]] || continue
      [ "$c" = block ] && blocking=1
      ;;
  esac
  picked="$picked $name"
done <<EOF
$triggers
EOF
case "$event" in UserPromptSubmit | PreToolUse)
  if [ -s "$state.next" ]; then
    while IFS= read -r name; do
      [ -f "$dir/$name" ] || continue
      grep -qxF -- "$name" "$state" 2>/dev/null && continue
      case " $picked " in *" $name "*) ;; *) picked="$picked $name" ;; esac
    done < "$state.next"
    rm -f "$state.next"
  fi
  ;;
esac
[ -n "$picked" ] || exit 0

body=""
late=""
largest_first="$(for name in $picked; do printf '%s %s\n' "$(wc -c < "$dir/$name")" "$name"; done | sort -rn | awk '{ print $2 }')"
for name in $largest_first; do
  text="$(awk 'NR == 1 && $0 == "---" { fm = 1; next } fm && $0 == "---" { fm = 0; next } !fm && (seen || $0 != "") { seen = 1; print }' "$dir/$name")"
  chunk="From ~/.claude/on-demand/$name:"$'\n\n'"$text"
  if [ $(( ${#body} + ${#chunk} )) -le 9600 ]; then
    body="$body${body:+$'\n\n'}$chunk"
  elif [ -n "$can_wait" ] && [ "${#chunk}" -le 9600 ]; then
    printf '%s\n' "$name" >> "$state.next"
    continue
  else
    late="$late${late:+, }~/.claude/on-demand/$name"
  fi
  printf '%s\n' "$name" >> "$state"
  [ "$event" = UserPromptSubmit ] && printf '%s\n' "$name" >> "$state.prompt"
done
[ -n "$late" ] && body="$body${body:+$'\n\n'}These apply too and did not fit here, so read each in full before going on: $late."

case "$event" in
  PreToolUse)
    if [ -n "$blocking" ]; then
      case "$tool $picked " in
        Edit\ * | Write\ * | MultiEdit\ * | NotebookEdit\ * | *" in-place-edits.md "*) : > "$state.refused" ;;
      esac
      jq -n --arg r "This call waits once for rules that load only when they apply, and they apply to it. Make the call again as they say, or the call they ask for in its place."$'\n\n'"$body" \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
    else
      jq -n --arg c "These rules load only when they apply, and they apply from this call on."$'\n\n'"$body" \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", additionalContext: $c}}'
    fi
    ;;
  Stop)
    asks "$subject" && : > "$state.asked"
    jq -n --arg c "This turn wrote text that these rules govern, and they load only when they apply. Check what the turn wrote against them and fix what breaks them, in the files the turn wrote too. Then, also when nothing broke them, write the closing message again in full as the turn's last message, its Prompt feedback section and last line included, without calling wrap_up again. The app draws the reply buttons from the turn's last message alone, so a note that the message stands, or no message at all, takes them away. The message says nothing of this check."$'\n\n'"$body" \
      '{hookSpecificOutput: {hookEventName: "Stop", additionalContext: $c}}'
    ;;
  *)
    jq -n --arg e "$event" --arg c "These rules load only when they apply, and they apply to this session now."$'\n\n'"$body" \
      '{hookSpecificOutput: {hookEventName: $e, additionalContext: $c}}'
    ;;
esac
