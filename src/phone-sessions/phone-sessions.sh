#!/usr/bin/env bash
# Run by phone-sessions.service. Reopens the Claude Code sessions started from the phone that were
# open when the computer went down, then keeps the list of open ones up to date.
#
# The Remote Control server ends its sessions when it stops, so each one comes back as a tmux session
# at the claude.ai address it had.
#
#   phone-sessions.sh run      what the service runs
#   phone-sessions.sh list     the phone sessions open now
set -uo pipefail
shopt -s nullglob

server=${PHONE_SESSIONS_SERVER:-claude-remote-control.service}
prefix=${PHONE_SESSIONS_PREFIX:-phone}
state=${PHONE_SESSIONS_STATE:-$HOME/.local/state/phone-sessions}
records=$HOME/.claude/sessions
projects=$HOME/.claude/projects
claude=$HOME/.local/bin/claude
max_age_days=7

list=$state/open.jsonl
failed=$state/failed.jsonl
mkdir -p "$state"

# One line per open phone session: a child of the server, or a session this script reopened. The
# address is null in one that is not connected to claude.ai.
open_sessions() {
  local main file pid parent
  main=$(systemctl --user show -p MainPID --value "$server")
  for file in "$records"/*.json; do
    pid=${file##*/} pid=${pid%.json}
    [[ $pid =~ ^[0-9]+$ && -r /proc/$pid/cgroup ]] || continue
    parent=$(ps -o ppid= -p "$pid" | tr -d ' ')
    if [[ $main == 0 || $parent != "$main" ]]; then
      # tmux moves each pane to a scope of its own, so the name is on the tmux server.
      [[ $(ps -o comm= -p "$parent") == tmux* ]] &&
        grep -q "/$prefix-[0-9a-f-]*\.scope" "/proc/$parent/cgroup" 2>/dev/null || continue
    fi
    jq -c --argjson pid "$pid" 'select(.pid == $pid)
      | {id: .sessionId, cwd, address: .bridgeSessionId, started: .startedAt}' "$file" 2>/dev/null
  done
}

# Archiving on claude.ai ends a session of the server, but leaves a reopened one running without an
# address. A lost connection does too, and that one stays open.
close_archived() {
  local id started file
  open_sessions | jq -r 'select(.address == null) | "\(.id) \(.started)"' | while read -r id started; do
    file=$(transcript_of "$id") || continue
    tail -n 200 "$file" | jq -r --argjson started "$started" 'select(.subtype == "informational")
      | select((.timestamp[0:19] + "Z" | fromdateiso8601) * 1000 >= $started) | .content // empty' |
      grep '^Remote Control disconnected' | tail -1 | grep -q 'ended or archived' || continue
    tmux -L "$prefix-${id%%-*}" kill-server 2>/dev/null && echo "$id  archived on claude.ai, closed"
  done
}

save() {
  { open_sessions; [[ ! -s $failed ]] || cat "$failed"; } > "$list.new" && mv "$list.new" "$list"
}

transcript_of() {
  local found=("$projects"/*/"$1".jsonl)
  (( ${#found[@]} > 0 )) && printf '%s\n' "${found[0]}"
}

# The name Claude gave the session, or else its first prompt.
title_of() {
  jq -rn '
    reduce inputs as $line ({};
      if $line.type == "assistant" then
        .set = (([$line.message.content[]? | select(.type == "tool_use")
          | select(.name | endswith("set_session_title")) | .input.title] | last) // .set)
      elif $line.type == "user" and .first == null and ($line.message.content | type) == "string" then
        .first = $line.message.content
      else . end)
    | .set // .first // "Phone session"
    | gsub("\\s+"; " ") | .[0:60]' "$1"
}

online() {
  local _
  for _ in {1..60}; do
    curl -s -o /dev/null --max-time 5 https://api.anthropic.com && return 0
    sleep 5
  done
  return 1
}

# Sessions inherit the display from here, and before Plasma is up there is none to open Chromium on.
display() {
  local _
  for _ in {1..30}; do
    systemctl --user show-environment | grep -E '^(WAYLAND_DISPLAY|DISPLAY)=' && return
    sleep 2
  done
}

linked() {
  open_sessions | jq -e --arg id "$1" 'select(.id == $id and .address != null)' > /dev/null
}

running() {
  open_sessions | jq -e --arg id "$1" 'select(.id == $id)' > /dev/null
}

# A session of the server has no line with its claude.ai address in its transcript. Without one,
# --resume gives it a new address, and its row at the old one stays in the app's sidebar, dead.
# keep_address <id> <address> <transcript>, which fails when it adds no line
keep_address() {
  [[ $2 == session_* ]] && ! grep -q '^{"type":"bridge-session"' "$3" || return 1
  jq -ce --arg id "$1" --arg address "cse_${2#session_}" '.oauthAccount // {}
    | select(.accountUuid and .organizationUuid)
    | {type: "bridge-session", sessionId: $id, bridgeSessionId: $address, lastSequenceNum: 0,
       ownerAccountUuid: .accountUuid, ownerOrganizationUuid: .organizationUuid}' \
    "$HOME/.claude.json" >> "$3"
}

# claude.ai keeps the title an address had, so the first reopening there sets it with /rename.
rename() {
  sleep 3
  tmux -L "$1" send-keys -l "/rename ${2%;}" && sleep 1 && tmux -L "$1" send-keys Enter
}

# reopen <id> <cwd> <address> <display variable>...
# By the name of the tmux socket, hide-remote-rows.sh knows the session and leaves out the second row
# its transcript adds to the app's sidebar. The usage mod marks no title here, as only a session of
# the server has the tools for it, so the phone and the machine go before it now, with no word on the
# cache.
reopen() {
  local id=$1 cwd=$2 address=$3; shift 3
  local file title model effort env=() flags=() is_kept= try _ name=$prefix-${id%%-*}
  file=$(transcript_of "$id") || { echo "$id  no transcript, left out"; return 0; }
  [[ -d $cwd ]] || { echo "$id  its folder $cwd is gone, left out"; return 0; }
  if [[ -z $(find -L "$file" -mtime "-$max_age_days") ]]; then
    echo "$id  not used for $max_age_days days, left out"
    return 0
  fi
  title="📱 🐧 $(title_of "$file")"
  model=$(jq -r 'select(.type == "assistant") | .message.model // "" | select(startswith("claude-"))' "$file" | tail -1)
  effort=$(jq -r 'select(.type == "assistant") | .effort // empty' "$file" | tail -1)
  [[ -z $model ]] || flags+=(--model "$model")
  [[ -z $effort ]] || flags+=(--effort "$effort")
  for _ in "$@"; do env+=(-e "$_"); done
  keep_address "$id" "$address" "$file" && is_kept=1

  for try in 1 2 3; do
    # A scope of its own keeps the session alive when this service restarts.
    systemd-run --user --scope --quiet --collect --unit="$name-$try-$$" -- \
      tmux -L "$name" new-session -d -s "$name" -x 200 -y 50 -c "$cwd" "${env[@]}" \
      "$claude" --resume "$id" --name "$title" --remote-control "$title" "${flags[@]}" \
      --permission-mode auto --chrome
    for _ in {1..30}; do
      sleep 2
      linked "$id" || continue
      [[ -z $is_kept ]] || rename "$name" "$title"
      echo "$id  open again: $title"
      return 0
    done
    tmux -L "$name" capture-pane -p 2>/dev/null | grep -v '^\s*$' | tail -5
    tmux -L "$name" kill-server 2>/dev/null
  done
  echo "$id  could not be reopened: $title"
  return 1
}

tell() {
  notify-send -a "Phone sessions" "$1" "$2" 2>/dev/null
}

reopen_all() {
  local line id cwd address shown=() pending=()
  [[ -s $list ]] || return 0
  mapfile -t pending < "$list"
  : > "$failed"
  if ! online; then
    cp "$list" "$failed"
    echo "no connection to claude.ai, nothing reopened"
    tell "Phone sessions not reopened" "No connection to claude.ai. The next restart tries again."
    return
  fi
  mapfile -t shown < <(display)
  for line in "${pending[@]}"; do
    id=$(jq -r .id <<< "$line") cwd=$(jq -r .cwd <<< "$line")
    address=$(jq -r '.address // "none"' <<< "$line")
    [[ $id =~ ^[0-9a-f-]{36}$ ]] || continue
    running "$id" && continue
    reopen "$id" "$cwd" "$address" "${shown[@]}" || printf '%s\n' "$line" >> "$failed"
  done
  [[ ! -s $failed ]] || tell "A phone session did not reopen" "journalctl --user -u phone-sessions says which."
}

case ${1:-} in
  run)
    reopen_all
    while :; do
      close_archived
      save
      sleep 60 & wait $!
    done
    ;;
  list) open_sessions ;;
  *) sed -n '2,9s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac
