#!/bin/bash
# Prints one line for each file Firefox is still downloading on this computer, whatever its folder.
# No line means that none is. Firefox keeps <name>.part open while it writes, and gives the file its
# own name at the end. A download that has written nothing for 15 minutes counts as stalled and is
# left out, so one that hangs does not keep the machine on all night.

set -u
proc=${PROC_DIR:-/proc}
pids=${FIREFOX_PIDS-$(pgrep -u "$(id -u)" firefox)}
stall=900
now=$(date +%s)

for pid in $pids; do
  for fd in "$proc/$pid"/fd/*; do
    file=$(readlink "$fd") || continue
    [[ $file == *.part ]] || continue
    changed=$(stat -c %Y "$file" 2>/dev/null) || continue
    [ $(( now - changed )) -ge $stall ] || echo "${file##*/} (download)"
  done
done | sort -u
