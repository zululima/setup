#!/bin/bash
# Reboots this desktop once sessions-at-work.sh of the gn skill lists no
# Claude Code session, on two reads 30 seconds apart, or after the given
# minutes, 60 when run bare. Started with systemd-run --user, so it outlives
# the session that starts it and logs to the user journal. The lights and
# screens stay as they are. A power-off is gn's instead.

set -u
at_work=${AT_WORK:-$HOME/.claude/skills/gn/sessions-at-work.sh}
minutes=${1:-60}
cap=$(( $(date +%s) + minutes * 60 ))

working() {
  local names
  names=$("$at_work" 2>/dev/null) || names="a check of the sessions that failed"
  paste -sd ';' <<<"$names" | sed 's/;/; /g'
}

clear=0
last=""
while [ "$(date +%s)" -lt "$cap" ]; do
  busy=$(working)
  if [ -z "$busy" ]; then
    clear=$(( clear + 1 ))
    [ $clear -ge 2 ] && break
  else
    clear=0
    [ "$busy" = "$last" ] || echo "waiting for: $busy"
  fi
  last=$busy
  sleep 30
done

if [ $clear -ge 2 ]; then
  echo "every session has ended its turn"
else
  echo "still working after $minutes minutes: $(working)"
fi
exec "${POWEROFF:-$HOME/.claude/skills/cachyos/poweroff-after.sh}" 0 reboot
