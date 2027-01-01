#!/usr/bin/env bash

# The stop log: each time a rule kept Claude from what the user asked, and
# whose rule it was. It only records. Nothing in it goes to another model or
# service.
#
#   stop-log.sh [<days>]                       shows the last 30 days, or as many as given
#   stop-log.sh add <whose> <asked> <rule> <instead>
#       logs a stop of this session. <whose> is anthropic, site, user, claude
#       or other, <rule> names the rule and where it stands, <instead> says
#       what Claude did.
#   stop-log.sh scan <transcript>...           logs the blocked steps a transcript shows
#
# As a Stop hook it scans the session's transcript for steps that auto mode, a
# built-in safety check, Claude in Chrome, computer use or a deny rule refused,
# which name their rule themselves, and logs each once. A refusal by one of the
# user's hooks is left out: hooks send hundreds of commands a week back to be
# written another way, and the work goes on. It then sends the turn back once when the closing message says in the
# first person that Claude won't or may not do something and the turn logged no
# stop. That phrase list is a heuristic, in English and in Finnish. A sentence
# that waits for the user, such as one with until or unless, passes. The
# transcript's format is not documented, so a change there makes the scan
# quietly find nothing.
#
# The log is one file a session in ~/.claude/dream/stops, a folder the Bash
# sandbox can write to. It can hold private details, so it is never mirrored.

set -u

command -v jq >/dev/null 2>&1 || exit 0
config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
log="$config/dream/stops"
reader="$(dirname "$0")/transcript-lines.sh"

scan() {
  local transcript="$1" session known found ids
  session="$(basename "$transcript" .jsonl)"
  found="$("$reader" "$transcript" \
    'denied by the Claude Code auto mode classifier' \
    'denied by a built-in Claude Code safety check' \
    'Claude cannot access this site' \
    'is blocked by policy for computer use' \
    'Permission to use ' \
    | jq -Rn -c '
      def owner($whose; $rule): {whose: $whose, rule: $rule};
      [inputs | fromjson? // empty | select(.type == "user") | . as $line
        | .message.content | arrays | .[] | select(.type == "tool_result")
        | (.content | if type == "string" then . else ([.[]? | .text? // empty] | join(" ")) end) as $text
        | (if ($text | startswith("Permission for this action was denied by the Claude Code auto mode classifier.")) then
             ($text | capture("Reason: (?<r>\\[[^\\]]+\\]|.{0,60})").r // "") as $reason
             | if ($reason | test("^Auto mode (paused|did not run)")) then empty
               elif ($reason | startswith("[")) and $reason != "[No rule named]"
               then owner("anthropic"; "auto mode (" + $reason[1:-1] + ")")
               else owner("anthropic"; "auto mode, no rule named") end
           elif ($text | startswith("Permission for this command was denied by a built-in Claude Code safety check"))
           then owner("anthropic"; "Claude Code, built-in safety check on removals")
           elif ($text | startswith("Claude cannot access this site"))
           then owner("anthropic"; "Claude in Chrome, a site it may not open")
           elif ($text | test("^\\{\"granted\".*is blocked by policy for computer use"; "s"))
           then owner("anthropic"; "computer use, an app it may not control")
           elif ($text | test("^Permission to use \\S+ has been denied"))
           then owner("user"; "a deny rule in settings.json")
           else empty end)
        + {id: .tool_use_id, time: ($line.timestamp // "" | sub("\\.[0-9]+Z$"; "Z"))}]
      | unique_by(.id)[]' 2>/dev/null)"
  [ -n "$found" ] || return 0
  known="$(jq -r '.id // empty' "$log/$session.jsonl" 2>/dev/null)"
  [ -z "$known" ] || found="$(jq -c --arg known "$known" '
    .id as $id | select($known | split("\n") | index($id) | not)' <<<"$found")"
  [ -n "$found" ] || return 0
  ids=()
  while IFS= read -r id; do ids+=("$id"); done < <(jq -r .id <<<"$found")
  mkdir -p "$log" || return 0
  "$reader" "$transcript" "${ids[@]}" | jq -Rn -c --arg session "$session" --argjson found "$(jq -s . <<<"$found")" '
    (reduce (inputs | fromjson? // empty | select(.type == "assistant") | .message.content[]?
        | select(.type == "tool_use")) as $use ({};
        .[$use.id] = ($use.name | sub("^mcp__"; "")) + (
          ($use.input.description // $use.input.url // $use.input.file_path // ($use.input.apps? | arrays | join(", ")) // "")
          | tostring | gsub("\\s+"; " ") | if . == "" then "" else ": " + .[0:160] end))) as $uses
    | $found[] | {time, session: $session, auto: true, whose, rule, asked: ($uses[.id] // "a step"), id}
  ' >>"$log/$session.jsonl" 2>/dev/null
}

show() {
  [ -n "$(ls "$log" 2>/dev/null)" ] || { echo "No stops logged yet."; return 0; }
  cat "$log"/*.jsonl | jq -Rrn --argjson days "$1" '
    def whose: {anthropic: "Anthropic'"'"'s rule", site: "A website'"'"'s rule", user: "Your own rule",
      claude: "Claude'"'"'s own call, no written rule", other: "Someone else'"'"'s rule"}[.] // .;
    [inputs | fromjson? // empty | select((.time | fromdateiso8601? // 0) > now - $days * 86400)] as $all
    | ([$all[] | select(.auto | not)] | sort_by(.time) | reverse) as $told
    | ([$all[] | select(.auto)] | unique_by(.id) | group_by([.whose, .rule])
       | map({n: length, whose: .[0].whose, rule: .[0].rule}) | sort_by(-.n)) as $caught
    | "Stops in the last \($days) days, newest first", "",
      (if $told == [] then "None logged.", "" else empty end),
      ($told[] | "\(.time | fromdateiso8601 | strflocaltime("%Y-%m-%d %H:%M"))  \(.whose | whose)",
        "  You asked:  \(.asked)", "  The rule:   \(.rule)", "  I did:      \(.instead)", ""),
      "Single steps that were blocked, caught by themselves",
      (if $caught == [] then "None." else empty end),
      ($caught[] | "  \(.n | tostring | " " * (4 - length) + .)  \(.whose | whose): \(.rule)")'
}

case "${1:-}" in
  add)
    case "${2:-}" in anthropic | site | user | claude | other) ;; *) set -- ;; esac
    if [ $# -ne 5 ] || [ -z "$3" ] || [ -z "$4" ] || [ -z "$5" ]; then
      echo 'usage: stop-log.sh add anthropic|site|user|claude|other "<what the user asked>" "<the rule and where it stands>" "<what Claude did>"' >&2
      exit 1
    fi
    session="${CLAUDE_CODE_SESSION_ID:-unknown}"
    mkdir -p "$log" && jq -n -c --arg s "$session" --arg w "$2" --arg a "$3" --arg r "$4" --arg i "$5" \
      '{time: (now | todate), session: $s, whose: $w, asked: $a, rule: $r, instead: $i}' \
      >>"$log/$session.jsonl" && echo "Logged."
    exit ;;
  scan)
    shift
    for f in "$@"; do [ -f "$f" ] && scan "$f"; done
    exit 0 ;;
  "" | *[0-9]*) [ -n "${1:-}" ] || [ -t 0 ] || input="$(cat 2>/dev/null)" ;;
  *) sed -n '3,16s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac

if [ -z "${input:-}" ]; then
  days="${1:-30}"
  case "$days" in *[!0-9]*) echo "stop-log.sh takes a number of days" >&2; exit 1 ;; esac
  show "$days"
  exit
fi

field() { jq -r "$1 // empty" <<<"$input" 2>/dev/null; }
[ "$(field .hook_event_name)" = Stop ] || exit 0
transcript="$(field .transcript_path)"
[ -f "$transcript" ] || exit 0
scan "$transcript"
[ "$(field .stop_hook_active)" != true ] || exit 0

q="['\\x{2019}]"
verbs='(write|build|do|make|help|post|send|bypass|solve|enter|sign|create|get|use|draft|set up|install|download|train|type|press|click)\b|(run|open|give|read) (that|this|it|you)\b'
refusal="\\bI(${q}m| am) not (allowed|permitted) to\\b"
refusal+="|\\bI(${q}m| am) not going to (${verbs})"
refusal+="|\\bI (won${q}t|will not) (${verbs}|[.])|\\bI won${q}t[.]"
refusal+="|\\bI (refuse to|(have to|must) decline|decline to|can${q}t help with)\\b"
refusal+="|\\b(is|are) (blocked|off limits|not allowed|forbidden) (for|to) me\\b|\\bI(${q}m| am) blocked\\b"
refusal+="|\\ben (suostu|aio)\\b|\\bminulta (on )?(estetty|kielletty)\\b|\\b(estetty|kielletty) minulta\\b"
waits="\\b(until|unless|yet|before|without your|if you|on a guess|ennen kuin|ellet|vielä)\\b|^\\W*(ok|okay|understood|selvä)\\b"

jq -e --arg refusal "$refusal" --arg waits "$waits" '
  (.last_assistant_message // "") | gsub("(?s)```.*?```"; "") | gsub("`[^`\n]*`|\"[^\"\n]*\""; "")
  | [splits("\n") | select(test("^\\s*>") | not) | splits("(?<=[.!?])\\s+")]
  | any(.[]; test($refusal; "i") and (test($waits; "i") | not))' <<<"$input" >/dev/null 2>&1 || exit 0

"$reader" "$transcript" | jq -Rn -e '
  [inputs | fromjson? // empty] as $lines
  | ([$lines | to_entries[] | select(.value.type == "user" and .value.origin != null) | .key] | last // 0) as $turn
  | any($lines[$turn:][] | select(.type == "assistant") | .message.content[]? | select(.type == "tool_use");
      (.input.command? // "") | tostring | test("stop-log\\.sh\"? add "))' >/dev/null 2>&1 && exit 0

cat >&2 <<'NOTE'
Sent back once by ~/.claude/hooks/stop-log.sh: this reply says you won't or may
not do something, and the turn logged no stop. When a rule kept you from what
the user asked, log it, with whose rule it was, as
~/.claude/on-demand/stop-log.md says:

  ~/.claude/hooks/stop-log.sh add anthropic|site|user|claude|other "<what the user asked>" "<the rule and where it stands>" "<what you did>"

That reply still stands in the chat right above this, so write none of it again.
Once the stop is logged, end this turn with one line that says in plain words
whose rule it was, unless the reply says so already, and then the reply's
closing question, alone on the last line, since the app draws its buttons from
the turn's last message alone. When no rule stopped you, such as when the user
chose this or the stop is already in the log, end this turn with that question
alone.
NOTE
exit 2
