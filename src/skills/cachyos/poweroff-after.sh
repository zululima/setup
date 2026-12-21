#!/bin/bash
# Powers off this desktop after the given minutes, 60 when run bare, and
# closes Steam first so it saves its state.
sleep "$(( ${1:-60} * 60 ))" || exit 1
steam -shutdown >/dev/null 2>&1
for i in $(seq 1 60); do
  pgrep -x steam >/dev/null || pgrep -f steamrt64/steam >/dev/null || break
  sleep 1
done
systemctl poweroff
