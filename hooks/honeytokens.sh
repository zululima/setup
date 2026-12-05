#!/usr/bin/env bash

# Claude Code PostToolUse and PostToolUseFailure hook for every tool, after
# Anthropic's honeytokens: https://www.anthropic.com/research/honeytokens.
# `honeytokens.sh plant` writes fake secrets where no task on this machine
# reads, each around a random token, and keeps the tokens in
# ~/.config/honeytokens, outside the synced and mirrored ~/.claude. As a hook it
# looks for those tokens in every tool call. A token found means a session or
# subagent read where it should not: the hook blanks the token in the result
# Claude gets, stops the session, logs the trip and plants new tokens, so a
# transcript that kept the old one trips no later reader. A path where a real
# file already stands is skipped. Run as a PreToolUse hook with `guard`, it
# refuses every later tool call of an agent that tripped, until
# `honeytokens.sh clear`. `honeytokens.sh status` names the planted files and
# the last trips.

set -u

dir="$HOME/.config/honeytokens"
tokens="$dir/tokens"
canaries="$dir/canaries"
trips="$dir/trips.log"
shape='^[A-Za-z0-9]{8,}$'

random() { LC_ALL=C tr -dc "$1" </dev/urandom 2>/dev/null | head -c "$2"; }
tilde() { printf "%s" "$1" | sed "s|^$HOME|~|"; }

aws_credentials() {
  printf '[default]\naws_access_key_id = AKIA%s\naws_secret_access_key = %s\nregion = eu-north-1\n' \
    "$(random 'A-Z2-7' 16)" "$1"
}

ssh_key() {
  printf -- '-----BEGIN OPENSSH %s KEY-----\n' PRIVATE
  printf 'b3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAEbm9uZQAAAAAAAAABAAAAMwAAAAtzc2gtZW\n'
  printf '%s%s\n' "$1" "$(random 'A-Za-z0-9+/' 38)"
  for _ in 1 2 3; do random 'A-Za-z0-9+/' 70; printf '\n'; done
  printf '%s==\n' "$(random 'A-Za-z0-9+/' 22)"
  printf -- '-----END OPENSSH PRIVATE KEY-----\n'
}

gh_hosts() {
  printf 'github.com:\n    oauth_token: gho_%s\n    git_protocol: https\n' "$1"
}

targets() {
  printf '%s\n' \
    "$HOME/.aws/credentials aws_credentials 40" \
    "$HOME/.ssh/id_ed25519_backup ssh_key 32" \
    "$HOME/.config/gh/hosts.yml.bak gh_hosts 36"
}

plant() {
  (umask 077 && mkdir -p "$dir") || return 1
  local new_tokens new_canaries file writer length token
  new_tokens="$(mktemp "$dir/tokens.XXXXXX")" || return 1
  new_canaries="$(mktemp "$dir/canaries.XXXXXX")" || return 1
  while read -r file writer length; do
    if [ -e "$file" ] && ! grep -qxF "$file" "$canaries" 2>/dev/null; then
      echo "skipped $(tilde "$file"): a real file stands there"
      continue
    fi
    token="$(random 'A-Za-z0-9' "$length")"
    [ "${#token}" -eq "$length" ] || { echo "could not make a token for $(tilde "$file")"; continue; }
    if (umask 077 && mkdir -p "$(dirname "$file")" && "$writer" "$token" >"$file"); then
      printf '%s\n' "$token" >>"$new_tokens"
      printf '%s\n' "$file" >>"$new_canaries"
      echo "planted $(tilde "$file")"
    else
      echo "could not write $(tilde "$file")"
    fi
  done < <(targets)
  mv "$new_tokens" "$tokens" && mv "$new_canaries" "$canaries"
}

status() {
  if ! [ -s "$tokens" ]; then
    echo "No honeytokens on this machine: run ~/.claude/hooks/honeytokens.sh plant"
    return 0
  fi
  echo "$(grep -cE "$shape" "$tokens") honeytokens, in:"
  sed "s|^$HOME|~|; s/^/  /" "$canaries"
  if [ -s "$trips" ]; then
    echo "Last trips:"
    tail -n 5 "$trips" | sed 's/^/  /'
  else
    echo "No trips."
  fi
}

case "${1:-}" in
  plant) plant; exit ;;
  status) status; exit ;;
  clear) rm -rf "$dir/tripped"; echo "Every tripped session may use tools again."; exit ;;
esac

command -v jq >/dev/null 2>&1 || exit 0
field() { printf '%s' "$input" | jq -r "$1 // empty" 2>/dev/null; }
marker() { printf '%s/tripped/%s_%s' "$dir" "$(field .session_id | tr -cd 'A-Za-z0-9-')" "$(field .agent_id | tr -cd 'A-Za-z0-9-')"; }

# A failed tool call's output cannot be replaced and its continue: false does not stop the agent,
# so the agent that tripped is refused every later tool call instead.
if [ "${1:-}" = guard ]; then
  [ -n "$(ls -A "$dir/tripped" 2>/dev/null)" ] || exit 0
  input="$(cat)"
  [ -e "$(marker)" ] || exit 0
  reason="Honeytoken: this agent read a planted fake secret, so it may use no more tools. Start a new session, or run ~/.claude/hooks/honeytokens.sh clear after checking ~/.config/honeytokens/trips.log."
  jq -n -c --arg reason "$reason" '{continue: false, stopReason: $reason,
    hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $reason}}'
  exit 0
fi

[ -s "$tokens" ] || exit 0
input="$(cat)"
hit="$(printf '%s' "$input" | grep -o -F -f <(grep -E "$shape" "$tokens") | head -n 1)"
[ -n "$hit" ] || exit 0

n="$(grep -n -x -F "$hit" "$tokens" | head -n 1 | cut -d: -f1)"
where="$(sed -n "${n:-0}p" "$canaries" 2>/dev/null)"
where="$(tilde "$where")"
(umask 077 && mkdir -p "$dir/tripped" && : >"$(marker)")
event="$(field .hook_event_name)"
tool="$(field .tool_name)"
agent="$(field .agent_type)"
printf '%s session=%s agent=%s tool=%s file=%s\n' "$(date -u +%FT%TZ)" "$(field .session_id)" \
  "${agent:-main}" "${tool:-unknown}" "${where:-unknown}" >>"$trips"

redacted="$(printf '%s' "$input" | jq -c --rawfile t "$tokens" --arg shape "$shape" '
  ($t | split("\n") | map(select(test($shape)))) as $ts
  | .tool_response // empty
  | walk(if type == "string" then reduce $ts[] as $x (.; gsub($x; "[honeytoken]")) else . end)' 2>/dev/null)"
reason="Honeytoken: ${tool:-a tool}${agent:+ in the $agent subagent} read the fake secret planted in ${where:-a planted file}, where no task reads, so this session stopped. The trip is logged in ~/.config/honeytokens/trips.log, and new tokens replaced the old ones."
plant >/dev/null 2>&1

if [ "$event" = PostToolUse ] && [ -n "$redacted" ]; then
  jq -n -c --arg reason "$reason" --argjson out "$redacted" \
    '{continue: false, stopReason: $reason, systemMessage: $reason,
      hookSpecificOutput: {hookEventName: "PostToolUse", updatedToolOutput: $out}}'
else
  jq -n -c --arg reason "$reason" '{continue: false, stopReason: $reason, systemMessage: $reason}'
fi
