#!/bin/zsh
# Sleep stays disabled so Claude runs go on with the lid shut. An app that holds the display
# awake, such as a Chrome tab capture, then keeps the display pipeline and the wallpaper drawing
# all night, so sleep the displays while the lid is shut with no external display connected.
# On battery macOS still reports a shut lid as causing sleep with an external display attached,
# so look for one: sleeping the displays would turn it off too.
# A display listed in black-screens beside this script shows nothing with the lid shut: it is put
# to sleep like the built-in one, or blacked out by ~/bin/display-black while a hold below keeps
# the Mac unlocked.
# The hotspot watcher is the exception: macOS locks the screen as the display turns off, and
# refuses a hotspot join while locked, so the display stays on while the watcher runs.
# So it does while ~/.claude/hooks/work-awake.sh holds it for a working Claude session, since a
# locked screen keeps a session's clicks and screen captures from reaching apps. While either
# holds it this run stays, dimming within 2 s of the lid shutting and undimming as it opens.
# While dimmed it removes the presence marker of ~/.claude/presence, so Claude's pushes reach the
# phone: nobody sits at a shut lid.
awake=~/Library/Caches/local.claude.hotspot-awake
saved=~/Library/Caches/local.claude.hotspot-brightness
work=~/Library/Caches/local.claude.work-awake.pid
black=($(/usr/bin/awk '/^[0-9a-f]+:[0-9a-f]+/ {print $1}' ${0:A:h}/black-screens 2>/dev/null))
black_screen() { (( $#black )) && ~/bin/display-black present $black }
hotspot_on() { [[ -e $awake && $(/bin/ps -p $(<$awake) -o command= 2>/dev/null) == *hotspot-return.sh* ]] }
work_on() { [[ -e $work && $(/bin/ps -p $(<$work) -o command= 2>/dev/null) == *work-awake.sh\ hold* ]] }
lid_shut() { [[ $(/usr/sbin/ioreg -r -k AppleClamshellState -d 1) == *'"AppleClamshellState" = Yes'* ]] }
unlocked() { [[ $(/usr/bin/osascript -l JavaScript -e 'ObjC.import("CoreGraphics"); ObjC.deepUnwrap(ObjC.castRefToObject($.CGSessionCopyCurrentDictionary())).CGSSessionScreenIsLocked ? "locked" : "unlocked"') == unlocked ]] }
external_display() {
  /usr/sbin/system_profiler SPDisplaysDataType -json 2>/dev/null | /usr/bin/python3 -I -c '
import json, sys
screens = [s for gpu in json.load(sys.stdin).get("SPDisplaysDataType", []) for s in gpu.get("spdisplays_ndrvs", [])]
sys.exit(0 if any(s.get("spdisplays_connection_type") != "spdisplays_internal" for s in screens) else 1)'
}
keep_on() {
  [[ -e ~/Library/Caches/local.claude.lid-sleep.shut ]] && exit 0
  touch ~/Library/Caches/local.claude.lid-sleep.shut
  print -r -- "$(date '+%F %T') lid shut, display kept on for $1" >> ~/Library/Logs/lid-sleep.log
  exit 0
}
holder() {
  if hotspot_on; then print -r -- "the hotspot watcher, pid $(<$awake)"
  else print -r -- "a working Claude session, pid $(<$work)"
  fi
}
watch_holds() {
  local shut=0 dimmed=0 blacker=0
  while hotspot_on || work_on; do
    if lid_shut; then
      if (( ! shut )); then
        shut=1
        (( $#black )) && { ~/bin/display-black hold $black >> ~/Library/Logs/lid-sleep.log & blacker=$! }
        if ! external_display; then
          [[ -e $saved ]] || { level=$(~/bin/display-brightness) && print -r -- $level > $saved }
          ~/bin/display-brightness 0 && dimmed=1
          rm -f /tmp/claude-client-present
          touch ~/Library/Caches/local.claude.lid-sleep.shut
          print -r -- "$(date '+%F %T') lid shut, display kept on and dimmed for $(holder)" >> ~/Library/Logs/lid-sleep.log
        elif black_screen >/dev/null; then
          dimmed=1
          rm -f /tmp/claude-client-present
          touch ~/Library/Caches/local.claude.lid-sleep.shut
        fi
      fi
    else
      if (( shut )); then
        shut=0
        rm -f ~/Library/Caches/local.claude.lid-sleep.shut
      fi
      (( blacker )) && kill $blacker 2>/dev/null
      blacker=0
      [[ -e $saved ]] && ~/bin/display-brightness $(<$saved) && rm -f $saved
      (( dimmed )) && unlocked && touch /tmp/claude-client-present
      dimmed=0
    fi
    sleep 2
  done
  if (( dimmed )) && lid_shut; then
    /usr/bin/pmset displaysleepnow
    print -r -- "$(date '+%F %T') no Claude session or hotspot watcher left, displays put to sleep" >> ~/Library/Logs/lid-sleep.log
    [[ -e $saved ]] && ~/bin/display-brightness $(<$saved) && rm -f $saved
  fi
  (( blacker )) && kill $blacker 2>/dev/null
}
{ hotspot_on || work_on } && watch_holds
state=$(/usr/sbin/ioreg -r -k AppleClamshellState -d 1)
if [[ $state == *'"AppleClamshellState" = Yes'* ]] && screen=$(black_screen); then
  /usr/bin/pmset displaysleepnow
  [[ -e ~/Library/Caches/local.claude.lid-sleep.shut ]] && exit 0
  touch ~/Library/Caches/local.claude.lid-sleep.shut
  print -r -- "$(date '+%F %T') lid shut, displays put to sleep with $screen connected" >> ~/Library/Logs/lid-sleep.log
  exit 0
fi
if [[ $state != *'"AppleClamshellState" = Yes'* || $state != *'"AppleClamshellCausesSleep" = Yes'* ]]; then
  rm -f ~/Library/Caches/local.claude.lid-sleep.shut
  [[ -e $saved ]] && ~/bin/display-brightness $(<$saved) && rm -f $saved
  exit 0
fi
hotspot_on && keep_on "the hotspot watcher, pid $(<$awake)"
external_display && keep_on "an external display"
/usr/bin/pmset displaysleepnow
[[ -e ~/Library/Caches/local.claude.lid-sleep.shut ]] && exit 0
touch ~/Library/Caches/local.claude.lid-sleep.shut
holders=$(/usr/bin/pmset -g assertions | /usr/bin/grep -E 'NoDisplaySleepAssertion|PreventUserIdleDisplaySleep named')
print -r -- "$(date '+%F %T') lid shut, displays put to sleep; held awake by: ${${holders:-nothing}//$'\n'/ | }" >> ~/Library/Logs/lid-sleep.log
