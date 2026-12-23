#!/usr/bin/env bash

# Tells Claude Code whether the user is at any of their machines. The presence
# listener of each machine keeps a local marker file while the user is at that
# machine. This script writes that into <shared dir>/<machine>, in a folder
# that Syncthing or the like carries between the machines, and reads the files
# the other machines wrote there. It keeps the marker file that
# CLAUDE_CLIENT_PRESENCE_FILE names while the user is at any of them, so a push
# reaches the phone only once they have left every machine. A machine that
# sleeps, is off or has no network stops renewing its file, and counts as left
# once the file is older than PRESENCE_LEASE seconds. install.sh runs it.

set -u

if [ $# -ne 3 ]; then
  echo "usage: share-presence.sh <local marker> <shared dir> <marker file>" >&2
  exit 64
fi
here=$1
shared=$2
marker=$3
every=${PRESENCE_EVERY:-15}
renew=${PRESENCE_RENEW:-240}
lease=${PRESENCE_LEASE:-600}

machine=$(uname -n)
machine=${machine%%.*}
own=$shared/$machine
mkdir -p "$shared" || exit 1

write_own() {
  printf '%s %s\n' "$1" "$2" >"$own"
  written=$1
  said=$2
}

# Prints the first other machine whose file says the user is at it.
elsewhere() {
  local file at state
  for file in "$shared"/*; do
    [ -f "$file" ] && [ "$file" != "$own" ] || continue
    read -r at state <"$file" || continue
    case $at in '' | *[!0-9]*) continue ;; esac
    if [ "$state" = here ] && [ $(($1 - at)) -le "$lease" ]; then
      echo "${file##*/}"
      return
    fi
  done
}

# A stopped script can no longer tell, so pushes go out as if no file were set.
stop() {
  rm -f "$marker"
  write_own "$(date +%s)" away
}
trap stop EXIT
trap 'exit 0' TERM INT

written=0
said=
last=
while :; do
  now=$(date +%s)
  state=away
  [ -e "$here" ] && state=here
  if [ "$state" != "$said" ] || { [ "$state" = here ] && [ $((now - written)) -ge "$renew" ]; }; then
    write_own "$now" "$state"
  fi
  if [ "$state" = here ]; then
    where=$machine
  else
    where=$(elsewhere "$now")
  fi
  if [ -n "$where" ]; then
    [ -e "$marker" ] || : >"$marker"
  else
    rm -f "$marker"
  fi
  if [ "${where:-nowhere}" != "$last" ]; then
    last=${where:-nowhere}
    echo "$(date '+%F %T') at $last"
  fi
  sleep "$every" &
  wait $!
done
