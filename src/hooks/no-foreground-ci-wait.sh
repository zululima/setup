#!/usr/bin/env bash

# Claude Code PreToolUse hook for Bash, which Claude Code also runs on the
# commands of Monitor calls. Refuses a wait on CI that the session holds
# itself: a gh run watch or gh pr checks --watch without run_in_background, at
# any timeout, and an until, while or for loop with a sleep in its body, given
# more than 60 seconds, that runs gh run view, gh run list, gh pr checks, gh pr view on the
# status check rollup or the API on runs, check runs or commit statuses, or
# that reads a file a background gh run watch of this session writes to: the
# file it sends its output to or its tasks/<id>.output, named in the loop or
# through a variable set to it. A watch in the background is refused when
# another command follows it, whose status the task notification would report
# in place of the run's, unless the call ends in exit $<variable>. Heredoc
# bodies are not looked at, nor quoted strings for the watch and loop words.

set -u

command -v jq >/dev/null 2>&1 || exit 0
input="$(cat)"
background="$(printf '%s' "$input" | jq -r '.tool_input.run_in_background // false' 2>/dev/null)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)" || exit 0
cmd="${cmd%%<<*}"
cmd="${cmd//\\$'\n'/ }"
cmd="${cmd//$'\n'/;}"

refuse() {
  cat >&2 <<'MSG'
Refused by ~/.claude/hooks/no-foreground-ci-wait.sh: this waits on a CI run in
the foreground, in a Monitor or in a polling loop. Under Pull requests in
~/.claude/CLAUDE.md, the one wait on CI is gh run watch <id> --exit-status per
run, started with the Bash tool's run_in_background and its output sent to a
file: its exit wakes the session, on a failure as on a pass. Start it that
way, then do other work or end the turn, naming the run it waits on. A short
retry, such as a few tries at a new run's id, goes through with a timeout of
60000 or less.
MSG
  exit 2
}

word='(^|[;&|(){}!]|[[:space:]])'
end='([^[:alnum:]_]|$)'
watch="gh[[:space:]]+(run[[:space:]]+watch|pr[[:space:]]+checks[[:space:]][^;&|]*--watch)$end"
bare="$(printf '%s\n' "$cmd" | sed -E "s/'[^']*'//g; s/\"[^\"]*\"//g")"

if [ "$background" = true ]; then
  # A && keeps a failed watch's status, and 2>&1 or &> starts no command.
  printf '%s\n' "$bare" | sed -E 's/[0-9]*>&[0-9-]+//g; s/&>//g; s/&&/ /g; s/[;|&]/ &/g' \
    | grep -Eq "${word}$watch.*[;|&][[:space:];|&]*[^[:space:];|&#)}]" || exit 0
  printf '%s\n' "$cmd" | grep -Eq 'exit[[:space:]]+"?\$\{?[[:alpha:]_][[:alnum:]_]*\}?"?[[:space:];)}]*$' && exit 0
  cat >&2 <<'MSG'
Refused by ~/.claude/hooks/no-foreground-ci-wait.sh: a command after the watch
replaces its exit status, so the task notification would say exit code 0 for a
failed run. Under Pull requests in ~/.claude/CLAUDE.md, no command follows the
watch in its call, and each run has a call of its own:

  gh run watch <id> --exit-status > <log> 2>&1

A step that has to follow in the same call passes the status on at its end:
rc=$?; <step>; exit $rc
MSG
  exit 2
fi

printf '%s\n' "$bare" | grep -Eq "${word}$watch" && refuse

timeout="$(printf '%s' "$input" | jq -r '.tool_input.timeout // .tool_input.timeout_ms // 120000 | floor' 2>/dev/null)"
case "$timeout" in '' | *[!0-9]*) timeout=120000 ;; esac
[ "$timeout" -le 60000 ] && exit 0
loop="${word}(until|while|for)[[:space:]]"
printf '%s\n' "$bare" | grep -Eq "$loop" || exit 0
printf '%s\n' "$bare" | grep -Eq "${loop}.*${word}do$end(.*[;&|(){}![:space:]/])?sleep[[:space:]].*${word}done$end" || exit 0

ci="gh[[:space:]]+(run[[:space:]]+(view|list)|pr[[:space:]]+checks|pr[[:space:]]+view[[:space:]][^;&|]*statusCheckRollup|api[[:space:]][^;&|]*(actions/runs|check-runs|check-suites|/status))"
printf '%s\n' "$cmd" | grep -Eq "${loop}(.*[;&|(){}![:space:]])?${ci}.*${word}done$end" && refuse

transcript="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)"
[ -n "$transcript" ] && [ -r "$transcript" ] || exit 0
grep -qF -e 'gh run watch' -e 'gh pr checks' "$transcript" || exit 0
names="$(jq -rn --arg w "$watch" '
  reduce (inputs | select(.type == "assistant" or .type == "user") | .message.content? | arrays | .[] | objects) as $c
    ({ids: {}, out: []};
     if $c.type == "tool_use" and $c.input.run_in_background? == true and (($c.input.command? // "") | test($w))
     then .ids[$c.id // ""] = true | .out += [$c.input.command]
     elif $c.type == "tool_result" and .ids[$c.tool_use_id // ""] then .out += [$c.content | tostring]
     else . end)
  | .out[]' "$transcript" 2>/dev/null \
  | grep -oE 'tasks/[[:alnum:]_-]+\.output|>>?[[:space:]]*[^[:space:];&|<>()]+' \
  | sed -E "s/^>>?[[:space:]]*//; s/[\"']//g; s#.*/##" \
  | grep -E '^[[:alnum:]_][[:alnum:]._-]*$' | grep -vxE 'null|[0-9]+' | sort -u \
  | sed 's/\./\\./g' | paste -sd '|' -)"
[ -n "$names" ] || exit 0

after='([^[:alnum:]._-]|$)'
refs="(^|[/[:space:]=<\"'])($names)$after"
for name in $(printf '%s\n' "$cmd" | grep -oE "[[:alpha:]_][[:alnum:]_]*=[\"']?([^;&|[:space:]]*/)?($names)$after" | sed 's/=.*//'); do
  refs+="|\\\$\\{?$name\\}?$end"
done
printf '%s\n' "$cmd" | grep -Eq "${loop}.*($refs).*${word}done$end" && refuse
exit 0
