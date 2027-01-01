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
#   trigger: tool :: <tool regex> :: <input regex> :: context|block|block-shared|skip
#   trigger: reply :: <regex>                     anywhere in the turn's closing message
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
# ends on what changed and its question, and one whose question is gone from
# the end after that goes back once more. A file comes once per session, and
# again after a clear or a compaction. A compaction drops the rules in the
# middle of a turn, so the hook then brings back at once those the session had
# that would send the reply back or refuse the next call: each that had refused
# a call and each with a reply trigger, one that counts several words only when
# it came with the turn's prompt or Claude's last five messages hold them. One
# of these that does not fit comes with the next tool call or prompt. A run
# killed at its timeout there leaves the list in <session>.had, and the next
# start, prompt or tool call brings the same rules back, those of the session's
# start too. Hook output over 10,000 characters reaches Claude only as a preview, so any other
# file that does not fit beside the rest is named for Claude to read instead. At
# a start other than after a compaction, such a file waits for the first
# prompt's hook, which comes before Claude acts, unless it is too long to fit
# even alone.
#
# A file's triggers are tried in the order they stand, so a context trigger
# above a block one lets a call run that already has the form the file asks
# for. A skip trigger leaves the file out of the call it matches, and a later
# call can still bring it. A block-shared trigger blocks a call that writes a
# memory note share-memories.sh would copy to colleagues, and passes over any
# other call.
#
# A prompt that a hook holds back, as safeguard-flag-suggest.sh does, takes the
# files that came with it along, so those come again with the next prompt.
#
# A refused edit does not stop the other calls of its message, so a test run or
# build sent beside it would run on the files as they were. The first such run is
# refused too, unless PostToolBatch has said that the message's calls are done.
#
# A prompt trigger reads what was typed, so a system-reminder block, such as the
# one the desktop app puts in front of a No folder session's first prompt, is cut
# out first. A task notification and a subagent's report come in as prompts but
# fire no prompt trigger, since no one typed them. A message from another session
# can ask for work, so its first line fires prompt triggers, and so does each
# line it quotes behind >, such as a prompt of the user's. The rest fires none.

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
had=""
back=""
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
    case "$source" in
      compact) cat "$state" "$state.next" >> "$state.had" 2>/dev/null; rm -f "$state" "$state.next" ;;
      clear) rm -f "$state" "$state.next" "$state.prompt" "$state.blocked" "$state.had" ;;
    esac
    [ "$source" = compact ] || can_wait=1
    find "$state_dir" -type f -mtime +14 -exec rm -f {} + 2>/dev/null
    kinds="start"
    subject="cwd=$(field .cwd) os=${ON_DEMAND_OS:-$(uname)} source=${source:-startup}"
    ;;
  UserPromptSubmit)
    kinds="prompt prompt-words"
    subject="$(field '.prompt // "" | gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "") | gsub("^\\s+"; "")')"
    case "$subject" in
      '<task-notification>'* | '<agent-message '*) kinds="" ;;
      '<cross-session-message '*) subject="$(printf '%s\n' "${subject#*>}" | awk '/^[[:space:]]*>/ || (NF && !n++)')" ;;
    esac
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
      printf '%s\n' "The closing message before this one ended with a question to the user, and the turn's last message now does not, so the app draws no reply buttons. That closing message still stands in the chat right above this, so write none of it again. End this turn with its question, word for word, alone on the last line, under at most one line on what it is about. A question answered since then stays out." >&2
      exit 2
    fi
    rm -f "$state.asked"
    kinds="reply reply-words"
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
# Whether the call names the memory folder of a checkout whose origin is under
# an owner in shared-memories.conf, read as share-memories.sh reads it. A folder
# name in a command that the shell still has to fill in counts as one. A file
# sync can bring a folder named after the home folder on the other system.
shared_note() {
  local owners root key user origin call
  owners="$(sed -n 's/^owners=//p' "$config/shared-memories.conf" 2>/dev/null | head -n 1)"
  [ -n "$owners" ] || return 1
  call="$subject"
  [ "$tool" = Bash ] || call="$(field .tool_input.file_path)"
  root="$(git -C "${CLAUDE_PROJECT_DIR:-$(field .cwd)}" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
  user="${HOME##*/}"
  for root in "${root%/.git}" "$HOME"/Projects/*; do
    [ -n "$root" ] || continue
    key="${root#"$HOME"}"
    key="${root//[^A-Za-z0-9]/-}|-(Users|home)-${user//[^A-Za-z0-9]/-}${key//[^A-Za-z0-9]/-}"
    [[ $call =~ \.claude/projects/($key)/memory/ ]] || continue
    origin="$(git -C "$root" remote get-url origin 2>/dev/null | sed -E 's#^(git@[^:]+:|ssh://[^/]+/|https?://[^/]+/)##')"
    case " $owners " in *" ${origin%%/*} "*) return 0 ;; esac
  done
  [ "$tool" = Bash ] && [[ $call =~ \.claude/projects/[^/]*[^/A-Za-z0-9-][^/]*/memory/ ]]
}
reader="$(dirname "$0")/transcript-lines.sh"
turn_text=""
turn_read=""
written() {
  [ -n "$turn_read" ] && return
  turn_read=1
  local transcript
  transcript="$(field .transcript_path)"
  [ -f "$transcript" ] || return
  turn_text="$("$reader" "$transcript" | jq -rs '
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
  ' 2>/dev/null)"
}

# The names a state file lists, on one line with a space around each, so that
# no trigger starts a grep of its own.
listed() { printf ' %s ' "$(tr '\n' ' ' 2>/dev/null < "$1")"; }
given="$(listed "$state")"
[ "$event" = Stop ] || [ ! -s "$state.had" ] || had="$(listed "$state.had")"
picked=""
blocking=""
skipped=""
while IFS=$'\t' read -r name kind a b c; do
  case " $kinds " in *" $kind "*) ;; *) continue ;; esac
  case "$given$picked $skipped " in *" $name "*) continue ;; esac
  case "$kind" in
    start|prompt|reply)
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
      case "$c" in
        skip) skipped="$skipped $name"; continue ;;
        block-shared) shared_note || continue ;;
      esac
      case "$c" in block*) blocking=1; printf '%s\n' "$name" >> "$state.blocked" ;; esac
      ;;
  esac
  picked="$picked $name"
done <<EOF
$triggers
EOF
if [ -n "$had" ]; then
  said="$(tail -c 8000000 "$(field .transcript_path)" 2>/dev/null | LC_ALL=C grep -F '"type":"assistant"' | LC_ALL=C grep -F '"type":"text"' | tail -n 5 |
    jq -Rr 'fromjson? | .message.content[]? | select(.type == "text") | .text' 2>/dev/null)"
  blocked="$(listed "$state.blocked")"
  prompted="$(listed "$state.prompt")"
  while IFS=$'\t' read -r name kind a b c; do
    case "$had" in *" $name "*) ;; *) continue ;; esac
    case " $picked $back " in *" $name "*) continue ;; esac
    if [[ $blocked != *" $name "* ]]; then
      case "$kind" in reply | reply-words) ;; start) [ "$event" != SessionStart ] || continue ;; *) continue ;; esac
      [ "$kind" = reply ] || [ "${b:-1}" -le 1 ] || [[ $prompted == *" $name "* ]] ||
        [ "$(words "$a" "$(prose "$said")")" -ge "$b" ] || continue
    fi
    back="$back $name"
  done <<<"$triggers"
fi
case "$event" in UserPromptSubmit | PreToolUse)
  if mv -f "$state.next" "$state.next.$$" 2>/dev/null; then
    while IFS= read -r name; do
      [ -f "$dir/$name" ] || continue
      case "$given$picked $back " in *" $name "*) continue ;; esac
      if [ "$event" = PreToolUse ]; then back="$back $name"; else picked="$picked $name"; fi
    done < "$state.next.$$"
    rm -f "$state.next.$$"
  fi
  ;;
esac
[ -n "$picked$back" ] || { [ -z "$had" ] || rm -f "$state.had"; exit 0; }

by_size() { for name in "$@"; do printf '%s %s\n' "$(wc -c < "$dir/$name")" "$name"; done | sort -rn | awk '{ print $2 }'; }
body=""
late=""
handed=""
for name in $(by_size $picked) $(by_size $back); do
  text="$(awk 'NR == 1 && $0 == "---" { fm = 1; next } fm && $0 == "---" { fm = 0; next } !fm && (seen || $0 != "") { seen = 1; print }' "$dir/$name")"
  chunk="From ~/.claude/on-demand/$name:"$'\n\n'"$text"
  if [ $(( ${#body} + ${#chunk} )) -le 9600 ]; then
    body="$body${body:+$'\n\n'}$chunk"
  elif { [ -n "$can_wait" ] || [[ " $back " == *" $name "* ]]; } && [ "${#chunk}" -le 9600 ]; then
    printf '%s\n' "$name" >> "$state.next"
    continue
  else
    late="$late${late:+, }~/.claude/on-demand/$name"
  fi
  handed="$handed$name"$'\n'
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
    jq -n --arg c "This turn wrote text that these rules govern, and they load only when they apply. Check what the turn wrote against them and fix what breaks them, in the files the turn wrote too. That reply still stands in the chat right above this, so write none of it again. When something broke them, end this turn with only what changed, a draft, a text to paste or a list of steps that changed written out whole, and then the reply's closing question, word for word, alone on the last line, since the app draws its buttons from the turn's last message alone. When nothing broke them, end it with that question alone. A reply that asked nothing ends with one line that says what it is about. Call wrap_up no more this turn. The message says nothing of this check."$'\n\n'"$body" \
      '{hookSpecificOutput: {hookEventName: "Stop", additionalContext: $c}}'
    ;;
  *)
    jq -n --arg e "$event" --arg c "These rules load only when they apply, and they apply to this session now."$'\n\n'"$body" \
      '{hookSpecificOutput: {hookEventName: $e, additionalContext: $c}}'
    ;;
esac
printf '%s' "$handed" >> "$state"
[ "$event" != UserPromptSubmit ] || printf '%s' "$handed" >> "$state.prompt"
[ -z "$had" ] || rm -f "$state.had"
