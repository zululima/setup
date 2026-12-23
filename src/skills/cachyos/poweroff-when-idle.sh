#!/bin/bash
# Turns off at once every Hue light the bridge reports on and reachable and
# has gn.sh cover the screens in black and turn the RAM lights off, then
# powers this desktop off once every Claude Code session here has ended its
# turn and its background work, on two reads 30 seconds apart, or after the
# given minutes, 60 when run bare. With reboot after the minutes it reboots
# instead and leaves the lights and screens as they are. Run as back, it stops
# the claude-poweroff unit and brings back the screens and lights. Each live
# session's process keeps its status in ~/.claude/sessions/<pid>.json; a busy
# one whose status and transcript have not changed for 15 minutes counts as
# stopped, such as one held by an approval prompt or a usage limit. Started
# with systemd-run --user, so it outlives the session that starts it and logs
# to the user journal.

set -u
dir=${CLAUDE_SESSIONS_DIR:-$HOME/.claude/sessions}
lit=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/claude-poweroff-lights
gn=${GN:-$HOME/.claude/skills/gn/gn.sh}
stall=900

lights() {
  . "${HUE_ENV:-$HOME/.config/hue-strip/env}" || return 1
  api="http://$HUE_BRIDGE/api/$HUE_KEY/lights"
}

switch() {
  curl -s -m 5 -X PUT "$api/$1/state" -d "{\"on\":$2}" | grep -q success &&
    echo "$(date +%T) light $1 $( [ "$2" = true ] && echo on || echo off)"
}

lights_off() {
  local reply on l
  lights || return
  for _ in 1 2 3 4 5; do
    reply=$(curl -s -m 5 "$api")
    jq -e 'type == "object"' <<<"$reply" >/dev/null 2>&1 && break
    reply=""
    sleep 3
  done
  [ -n "$reply" ] || { echo "$(date +%T) no light list from the bridge"; return; }
  on=$(jq -r 'to_entries[] | select(.value.state.on and .value.state.reachable) | .key' \
    <<<"$reply")
  [ -n "$on" ] || { echo "$(date +%T) no light is on"; return; }
  printf '%s\n' "$on" >>"$lit"
  for l in $on; do switch "$l" false; done
}

if [ "${1:-}" = back ]; then
  systemctl --user stop claude-poweroff 2>/dev/null
  if [ -s "$lit" ] && lights; then
    for l in $(sort -u "$lit"); do switch "$l" true; done
  fi
  rm -f "$lit"
  "$gn" back
  exit 0
fi

minutes=${1:-60}
action=${2:-poweroff}
cap=$(( $(date +%s) + minutes * 60 ))

if [ "$action" = poweroff ]; then
  "$gn" wait
  lights_off
fi

bare() { LC_ALL=C sed -E 's/^(([^ -~]+|[0-9]+m|<1m) )+//' <<<"$1"; }

in_progress() {
  local now f pid start id cwd status since name pdir
  now=$(date +%s)
  for f in "$dir"/*.json; do
    [ -e "$f" ] || continue
    pid=""
    IFS=$'\t' read -r pid start id cwd status since name < <(jq -r '
      select(.entrypoint == "claude-desktop" or .entrypoint == "cli")
      | select((.pidDomain // "linux:") | startswith("linux:"))
      | [.pid, .procStart, .sessionId, .cwd, .status,
         ((.statusUpdatedAt // 0) / 1000 | floor), (.name // "")] | @tsv' "$f" 2>/dev/null)
    [ -n "${pid:-}" ] && [ -r "/proc/$pid/stat" ] || continue
    [ "$(awk '{print $22}' "/proc/$pid/stat")" = "$start" ] || continue
    if [[ $name =~ ^([^ ]+\ )*⚙ ]]; then
      printf '%s (background work)\n' "$(bare "$name")"
    elif [ "$status" = busy ]; then
      pdir="$HOME/.claude/projects/$(printf %s "$cwd" | sed 's/[^A-Za-z0-9]/-/g')"
      if [ $(( now - since )) -lt $stall ] ||
        [ -n "$(find "$pdir/$id.jsonl" "$pdir/$id" -newermt "@$(( now - stall ))" -print -quit 2>/dev/null)" ]; then
        printf '%s\n' "$(bare "$name")"
      fi
    fi
  done
}

listed() { in_progress | paste -sd ';' | sed 's/;/; /g'; }

clear=0
last=""
while [ "$(date +%s)" -lt "$cap" ]; do
  busy=$(listed)
  if [ -z "$busy" ]; then
    clear=$(( clear + 1 ))
    [ $clear -ge 2 ] && break
  else
    clear=0
    [ "$busy" = "$last" ] || echo "$(date +%T) waiting for: $busy"
  fi
  last=$busy
  sleep 30
done

if [ $clear -ge 2 ]; then
  echo "$(date +%T) every session has ended its turn"
else
  echo "$(date +%T) still working after $minutes minutes: $(listed)"
fi
exec "${POWEROFF:-$HOME/.claude/skills/cachyos/poweroff-after.sh}" 0 "$action"
