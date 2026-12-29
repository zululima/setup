#!/bin/bash
# Run by the LaunchAgent local.claude.phone-sessions, which install-mac.sh sets up. Reopens the
# Claude Code sessions started from the phone that ended because the Remote Control server stopped:
# it gives up after 10 to 12 minutes without a network, and a restart ends it too.
# phone-sessions.sh does the same on Linux, after a restart alone.
#
# A session that comes back runs in tmux at the claude.ai address it had. One archived on claude.ai
# stays closed.
#
#   phone-sessions-mac.sh run      what the LaunchAgent runs
#   phone-sessions-mac.sh list     the phone sessions open now
set -uo pipefail
shopt -s nullglob

server=${PHONE_SESSIONS_SERVER:-local.claude.remote-control}
prefix=${PHONE_SESSIONS_PREFIX:-phone}
state=${PHONE_SESSIONS_STATE:-$HOME/.local/state/phone-sessions}
records=$HOME/.claude/sessions
projects=$HOME/.claude/projects
claude=$HOME/.local/bin/claude
max_age_days=7
every=60
# How long a session is missing beside a server that still runs before it counts as archived, and
# how long a reopened one has no address before it is started again.
settle=90

# One line per session to keep open, with the pid of the server it belongs to, or "tmux".
list=$state/open.jsonl
failed=$state/failed.jsonl
mkdir -p "$state"

say() { printf '%s  %s\n' "$(date '+%F %T')" "$*"; }

server_pid() { launchctl print "gui/$UID/$server" 2>/dev/null | awk '$1 == "pid" { print $3; exit }'; }

online() { curl -s -o /dev/null --max-time 5 https://api.anthropic.com; }

seconds_since() { echo $(( $(date +%s) - $(stat -f %m "$1") )); }

# The address is null in a session that is not connected to claude.ai. A reopened one has its title
# as its name, after any marks the usage mod put before it.
open_sessions() {
  local main file pid parent owner
  main=$(server_pid)
  for file in "$records"/*.json; do
    pid=${file##*/} pid=${pid%.json}
    [[ $pid =~ ^[0-9]+$ ]] || continue
    parent=$(ps -o ppid= -p "$pid" | tr -d ' ')
    [[ -n $parent ]] || continue
    if [[ $parent == "$main" ]]; then owner=$main
    elif [[ $(ps -o command= -p "$parent") == *"tmux -L $prefix-"* ]]; then owner=tmux
    else continue
    fi
    jq -c --argjson pid "$pid" --arg owner "$owner" 'select(.pid == $pid)
      | {id: .sessionId, cwd, address: .bridgeSessionId, started: .startedAt, status, owner: $owner,
         title: (if $owner == "tmux" then .name // "" | sub("^([^\\p{L}\\p{N}]+ )?(([0-9]+|<1)[mh] )?"; "") else null end)}' \
      "$file" 2>/dev/null
  done
}

# Any process that has the session open, the desktop app's included.
in_use() {
  local file pid
  for file in "$records"/*.json; do
    pid=$(jq -r --arg id "$1" 'select(.sessionId == $id) | .pid' "$file" 2>/dev/null)
    [[ -n $pid ]] && kill -0 "$pid" 2>/dev/null && return 0
  done
  return 1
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

archived() {
  local file
  file=$(transcript_of "$1") || return 1
  tail -n 200 "$file" | jq -r --argjson started "$2" 'select(.subtype == "informational")
    | select((.timestamp[0:19] + "Z" | fromdateiso8601) * 1000 >= $started) | .content // empty' |
    grep '^Remote Control disconnected' | tail -1 | grep -q 'ended or archived'
}

forget() {
  jq -c --arg id "$1" 'select(.id != $id)' "$list" > "$list.new" && mv "$list.new" "$list"
  rm -f "$state/$1.missing" "$state/$1.unlinked"
}

# Archiving on claude.ai ends a session of the server, but leaves a reopened one running without an
# address. A long outage does too, and that one is started again.
check_reopened() {
  local id started status address
  open_sessions | jq -r 'select(.owner == "tmux") | "\(.id) \(.started) \(.status) \(.address)"' |
    while read -r id started status address; do
      if [[ $address != null ]]; then rm -f "$state/$id.unlinked"; continue; fi
      if archived "$id" "$started"; then
        tmux -L "$prefix-${id%%-*}" kill-server 2>/dev/null
        forget "$id"
        say "$id  archived on claude.ai, closed"
        continue
      fi
      [[ -e $state/$id.unlinked ]] || touch "$state/$id.unlinked"
      (( $(seconds_since "$state/$id.unlinked") >= settle )) && [[ $status == idle ]] && online || continue
      say "$id  lost its connection"
      tmux -L "$prefix-${id%%-*}" kill-server 2>/dev/null
      rm -f "$state/$id.unlinked"
    done
}

# Adds the open sessions to the list. One already there stays on it once it is gone, until
# reopen_missing has decided why it went.
save() {
  { open_sessions; [[ ! -s $list ]] || cat "$list"; } |
    jq -sc 'unique_by(.id)[]' > "$list.new" && mv "$list.new" "$list"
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

# reopen <id> <cwd> <title> <address>
# By the name of the tmux socket, hide-remote-rows.sh knows the chat and leaves out the second row its
# transcript adds to the app's sidebar. The usage mod marks no title here, as only a session of the
# server has the tools for it, so the phone and the machine go before it now, with no word on the
# cache.
reopen() {
  local id=$1 cwd=$2 title=$3 address=$4 file model effort flags=() is_kept= _ name=$prefix-${1%%-*}
  file=$(transcript_of "$id") || { say "$id  no transcript, left out"; return 0; }
  [[ -d $cwd ]] || { say "$id  its folder $cwd is gone, left out"; return 0; }
  if [[ -z $(find -L "$file" -mtime "-$max_age_days") ]]; then
    say "$id  not used for $max_age_days days, left out"
    return 0
  fi
  [[ -n $title ]] || title=$(title_of "$file")
  model=$(jq -r 'select(.type == "assistant") | .message.model // "" | select(startswith("claude-"))' "$file" | tail -1)
  effort=$(jq -r 'select(.type == "assistant") | .effort // empty' "$file" | tail -1)
  [[ -z $model ]] || flags+=(--model "$model")
  [[ -z $effort ]] || flags+=(--effort "$effort")
  title="📱 🍎 $title"
  keep_address "$id" "$address" "$file" && is_kept=1

  # Without --no-chrome the first start waits at a question about browser tools, which the server's
  # own sessions do not have either.
  for _ in 1 2 3; do
    tmux -L "$name" new-session -d -s "$name" -x 200 -y 50 -c "$cwd" \
      "$claude" --resume "$id" --name "$title" --remote-control "$title" ${flags[@]+"${flags[@]}"} \
      --permission-mode auto --no-chrome 3<&-
    for _ in {1..30}; do
      sleep 2
      linked "$id" || continue
      [[ -z $is_kept ]] || rename "$name" "$title"
      say "$id  open again: $title"
      return 0
    done
    tmux -L "$name" capture-pane -p 2>/dev/null | grep -v '^[[:space:]]*$' | tail -5
    tmux -L "$name" kill-server 2>/dev/null
  done
  say "$id  could not be reopened: $title"
  return 1
}

# Tells a session that was archived from one whose server stopped, and reopens the second kind.
reopen_missing() {
  local main line id cwd owner title address
  [[ -s $list ]] || return 0
  main=$(server_pid)
  while IFS= read -r line <&3; do
    id=$(jq -r .id <<< "$line")
    [[ $id =~ ^[0-9a-f-]{36}$ ]] || continue
    if running "$id"; then rm -f "$state/$id.missing"; continue; fi
    if in_use "$id"; then
      # Also true for a few seconds of a session that is just ending.
      [[ -e $state/$id.missing ]] || touch "$state/$id.missing"
      (( $(seconds_since "$state/$id.missing") >= settle )) || continue
      say "$id  opened elsewhere on this Mac, left to it"
      forget "$id"
      continue
    fi
    owner=$(jq -r .owner <<< "$line")
    if [[ -n $main && $owner == "$main" ]]; then
      [[ -e $state/$id.missing ]] || touch "$state/$id.missing"
      (( $(seconds_since "$state/$id.missing") >= settle )) && online || continue
      say "$id  archived on claude.ai"
      forget "$id"
      continue
    fi
    online || return 0
    cwd=$(jq -r .cwd <<< "$line") title=$(jq -r '.title // empty' <<< "$line")
    address=$(jq -r '.address // "none"' <<< "$line")
    say "$id  not running, reopening"
    if ! reopen "$id" "$cwd" "$title" "$address"; then
      online || return 0
      printf '%s\n' "$line" >> "$failed"
    fi
    forget "$id"
  done 3< <(cat "$list")
}

case ${1:-} in
  run)
    # What could not be reopened gets another try at each start.
    [[ ! -s $failed ]] || { cat "$failed" >> "$list"; : > "$failed"; }
    while :; do
      check_reopened
      reopen_missing
      save
      sleep "$every" & wait $!
    done
    ;;
  list) open_sessions ;;
  *) sed -n '2,11s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac
