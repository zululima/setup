#!/usr/bin/env bash

# Waits until each Claude desktop session named by its local_ id has ended its
# turn, so that a restart, a logout or a quit of the app cuts none of them. The
# app writes lastTurnEdgeAt into a session's record when a turn starts or ends
# and lastActivityAt while it works, so a session counts as idle once the two
# lie within 2 seconds of each other on two reads 30 seconds apart. A turn that
# ended with background work still running looks idle there, so a title whose
# usage mod marks include its gear emoji counts as working. So does a turn held
# in its first step by a long command or an approval, which Linux tells apart: a
# session whose title sessions-at-work.sh of the gn skill lists is working. The
# record is flushed with a lag, so list_sessions stays the check before the
# restart: this only says when to make it. On Linux it also waits for each to-do
# session that claude-prompt-spawner runs in tmux and that list names, since the
# app has no record of those, and it runs with no id to wait for them alone.
# Exits 0 once all are idle, 2 after 16 hours.

set -u
at_work=${AT_WORK:-$HOME/.claude/skills/gn/sessions-at-work.sh}
[ "$(uname)" = Linux ] && [ -x "$at_work" ] || at_work=""
[ $# -gt 0 ] || [ -n "$at_work" ] || { echo "usage: sessions-idle-wait.sh local_<id>..." >&2; exit 64; }

record() {
  ls -t "$HOME/Library/Application Support/Claude/claude-code-sessions"/*/*/"$1.json" \
    "$HOME/.config/Claude/claude-code-sessions"/*/*/"$1.json" 2>/dev/null | head -1
}

# The list prints titles without the marks the usage mod puts in front of them.
listed() {
  local title name
  title=$(jq -r '.title // ""' "$(record "$1")")
  while IFS= read -r name; do
    name=${name% (background work)}
    name=${name% (agents)}
    [ -n "$name" ] || continue
    [[ $title == "$name" || $title == *" $name" ]] && return 0
  done <<<"$names"
  return 1
}

state() {
  local s
  s=$(jq -r 'if .isArchived == true then "archived"
    elif ((.title // "") | test("^([^ ]+ )*⚙")) then "working"
    elif ((.lastActivityAt // 0) - (.lastTurnEdgeAt // 0)) < 2000
    then "idle \(.lastTurnEdgeAt)" else "working" end' "$(record "$1")")
  [[ $s != idle* ]] || ! listed "$1" || s=working
  echo "$s"
}

ids=("$@")
for id in "${ids[@]}"; do
  [ -n "$(record "$id")" ] || { echo "no record for $id" >&2; exit 66; }
done

names=""
prev=()
todo_prev=unread
for ((n = 1; n <= 1920; n++)); do
  all=1
  line=""
  [ -z "$at_work" ] || names=$("$at_work" 2>/dev/null) || names="to-dos unread"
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
    todo=$(grep -F 'to-dos ' <<<"$names" | paste -sd ';' -)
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
