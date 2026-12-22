#!/usr/bin/env bash

# Closes the Claude desktop app's "Claude archived" and "Claude moved to top
# level" banners the moment KDE Plasma gets them. The app posts them through
# org.freedesktop.Notifications when Claude archives or detaches a session
# without an approval card, and no setting of its own stops them. Plasma lets
# any client close a notification by its id, so this watches Notify calls for
# those titles, reads the id from Plasma's reply and closes it. The systemd user
# unit that install.sh writes runs it with the graphical session.

set -u

declare -A pending=()

stdbuf -oL busctl --user monitor --json=short \
  --match="type='method_call',interface='org.freedesktop.Notifications',member='Notify'" \
  --match="type='method_return',sender='org.freedesktop.Notifications'" |
  jq --unbuffered -r '
    if .type == "method_call" and .member == "Notify"
       and ((.payload.data[3] // "") | tostring
         | test("^Claude (archived(: | a session$)|moved (to top level: |a session to top level$))"))
    then "call \(.sender) \(.cookie) \(.payload.data[3])"
    elif .type == "method_return" and .payload.type == "u"
    then "return \(.destination) \(.reply_cookie) \(.payload.data[0])"
    else empty end' |
  while read -r kind who cookie rest; do
    key="$who $cookie"
    if [[ $kind == call ]]; then
      pending[$key]=$rest
    elif [[ -n ${pending[$key]+set} ]]; then
      title=${pending[$key]}
      unset "pending[$key]"
      busctl --user call org.freedesktop.Notifications /org/freedesktop/Notifications \
        org.freedesktop.Notifications CloseNotification u "$rest" >/dev/null &&
        echo "closed banner $rest: $title"
    fi
  done
