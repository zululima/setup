#!/usr/bin/env bash

# Waits until each Claude desktop session named by its local_ id has ended its
# turn, so that a restart, a logout or a quit of the app cuts none of them. The
# app writes lastTurnEdgeAt into a session's record when a turn starts or ends
# and lastActivityAt while it works, so a session counts as idle once the two
# lie within 2 seconds of each other on two reads 30 seconds apart. A turn that
# ended with background work still running looks idle there, so a title whose
# usage mod marks include its gear emoji counts as working. The record is
# flushed with a lag, so list_sessions stays the check before the restart: this
# only says when to make it. On Linux it also waits for each to-do session that
# claude-prompt-spawner runs in tmux and sessions-at-work.sh of the gn skill
# lists, since the app has no record of those, and it runs with no id to wait for
# them alone. Exits 0 once all are idle, 2 after 16 hours.

set -u
at_work=${AT_WORK:-$HOME/.claude/skills/gn/sessions-at-work.sh}
[ "$(uname)" = Linux ] && [ -x "$at_work" ] || at_work=""
[ $# -gt 0 ] || [ -n "$at_work" ] || { echo "usage: sessions-idle-wait.sh local_<id>..." >&2; exit 64; }

record() {
  ls -t "$HOME/Library/Application Support/Claude/claude-code-sessions"/*/*/"$1.json" \
    "$HOME/.config/Claude/claude-code-sessions"/*/*/"$1.json" 2>/dev/null | head -1
}

state() {
  jq -r 'if .isArchived == true then "archived"
    elif ((.title // "") | test("^([^ ]+ )*⚙")) then "working"
    elif ((.lastActivityAt // 0) - (.lastTurnEdgeAt // 0)) < 2000
    then "idle \(.lastTurnEdgeAt)" else "working" end' "$(record "$1")"
}

todos() {
  local names
  names=$("$at_work" 2>/dev/null) || names="to-dos unread"
  grep -F 'to-dos ' <<<"$names" | paste -sd ';' -
}

ids=("$@")
for id in "${ids[@]}"; do
  [ -n "$(record "$id")" ] || { echo "no record for $id" >&2; exit 66; }
done

prev=()
todo_prev=unread
for ((n = 1; n <= 1920; n++)); do
  all=1
  line=""
  for i in "${!ids[@]}"; do
    s=$(state "${ids[$i]}")
    case $s in
      idle*) [ "${prev[$i]:-}" = "$s" ] || all=0 ;;
      archived) ;;
      *) all=0 ;;
    esac
    prev[$i]=$s
    line+=" ${ids[$i]:6:8}=${s%% *}"
  done
  if [ -n "$at_work" ]; then
    todo=$(todos)
    [ -z "$todo$todo_prev" ] || all=0
    todo_prev=$todo
    line+=" ${todo:-no to-do session at work}"
  fi
  echo "$(date '+%H:%M:%S')$line"
  [ $all = 1 ] && { echo "all idle"; exit 0; }
  sleep 30
done
echo "still working after 16 hours"
exit 2
