#!/bin/bash
# Turns the Hue strip off at once, then powers this desktop off once every
# Claude Code session here has ended its turn and its background work, on two
# reads 30 seconds apart, or after the given minutes, 60 when run bare. With
# reboot after the minutes it reboots instead and leaves the strip on. Each
# live session's process keeps its status in ~/.claude/sessions/<pid>.json; a
# busy one whose status and transcript have not changed for 15 minutes counts
# as stopped, such as one held by an approval prompt or a usage limit. Started
# with systemd-run --user, so it outlives the session that starts it and logs
# to the user journal.

set -u
minutes=${1:-60}
action=${2:-poweroff}
cap=$(( $(date +%s) + minutes * 60 ))
dir=${CLAUDE_SESSIONS_DIR:-$HOME/.claude/sessions}
stall=900

if [ "$action" = poweroff ]; then
  "${HUE_STRIP:-$HOME/.local/bin/hue-strip}" off && echo "$(date +%T) strip off"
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
