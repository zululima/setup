#!/usr/bin/env bash

# Claude Code UserPromptSubmit hook for pierumikki, a service that listens to a
# microphone on the user's chair for farts. When a prompt says no more than
# "farted", in any session on the computer that runs the service, this has the
# service write the microphone's last 2 minutes to the folder its --keep option
# names, and tells the session which file to read. The user said yes to that
# word alone, so no other prompt saves anything. Without the service, or with
# one that runs without --keep, it does nothing: a version that lacks the option
# would end at the signal. FART_REPORT_UNIT names another service in tests.

set -u
command -v jq >/dev/null 2>&1 && command -v systemctl >/dev/null 2>&1 || exit 0

# The desktop app puts a system-reminder block in front of the first prompt of a No folder session.
prompt="$(jq -r '.prompt // "" | gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "")
  | ascii_downcase | gsub("[\\s.,!]+"; " ") | gsub("^ | $"; "")' 2>/dev/null)"
printf '%s\n' "$prompt" | grep -Eqx '(i )?(just )?farted( again| now| just now)?' || exit 0

unit="${FART_REPORT_UNIT:-pierumikki.service}"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
pid="$(systemctl --user show "$unit" -p MainPID --value 2>/dev/null)"
case "$pid" in "" | 0 | *[!0-9]*) exit 0 ;; esac
folder="$(tr '\0' '\n' <"/proc/$pid/cmdline" 2>/dev/null | sed -n '/^--keep$/{n;p;q;}')"
[ -n "$folder" ] || exit 0

start="$(date +%s)"
kill -USR1 "$pid" 2>/dev/null || exit 0
saved=""
for _ in 1 2 3 4 5 6 7 8 9 10; do
  sleep 0.2
  for second in "$start" "$((start + 1))" "$((start + 2))"; do
    [ -s "$folder/$second.wav" ] && saved="$folder/$second.wav" && break 2
  done
done

if [ -n "$saved" ]; then
  text="pierumikki has saved what the chair microphone heard in the 2 minutes before this prompt, or since it last turned on, to $saved. A few seconds later ${saved%.wav}.tsv has the level and scores of each quarter second, and the service's log has the sounds it let through. The recording holds the user's talk too: it stays on this computer, outside synced folders, and goes into no request to a service."
else
  text="The user reported a fart, and pierumikki saved no recording of it: journalctl --user -u $unit -n 5 says why, such as that the microphone was off because nothing recorded it."
fi
jq -n --arg text "$text" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $text}}'
exit 0
