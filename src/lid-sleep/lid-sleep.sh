#!/bin/zsh
# Sleep stays disabled so Claude runs go on with the lid shut. An app that holds the display
# awake, such as a Chrome tab capture, then keeps the display pipeline and the wallpaper drawing
# all night, so sleep the displays while the lid is shut with no external display connected.
# On battery macOS still reports a shut lid as causing sleep with an external display attached,
# so look for one: sleeping the displays would turn it off too.
# The hotspot watcher is the exception: macOS locks the screen as the display turns off, and
# refuses a hotspot join while locked, so the display stays on while the watcher runs.
# So it does while ~/.claude/hooks/work-awake.sh holds it for a working Claude session, since a
# locked screen keeps a session's clicks and screen captures from reaching apps. While either
# holds it this run stays, dimming within 2 s of the lid shutting and undimming as it opens.
# While dimmed it removes the presence marker of ~/.claude/presence, so Claude's pushes reach the
# phone: nobody sits at a shut lid.
# display-black dims an idle screen to 0 with the lid open and keeps the level it found in $idle.
awake=~/Library/Caches/local.claude.hotspot-awake
saved=~/Library/Caches/local.claude.hotspot-brightness
idle=~/Library/Caches/local.claude.idle-brightness
work=~/Library/Caches/local.claude.work-awake.pid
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
  local shut=0 dimmed=0
  while hotspot_on || work_on; do
    if lid_shut; then
      if (( ! shut )); then
        shut=1
        if ! external_display; then
          [[ -e $saved ]] || { level=$(cat $idle 2>/dev/null || ~/bin/display-brightness) && print -r -- $level > $saved }
          ~/bin/display-brightness 0 && dimmed=1
          rm -f /tmp/claude-client-present
          touch ~/Library/Caches/local.claude.lid-sleep.shut
          print -r -- "$(date '+%F %T') lid shut, display kept on and dimmed for $(holder)" >> ~/Library/Logs/lid-sleep.log
        fi
      fi
    else
      if (( shut )); then
        shut=0
        rm -f ~/Library/Caches/local.claude.lid-sleep.shut
      fi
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
}
{ hotspot_on || work_on } && watch_holds
state=$(/usr/sbin/ioreg -r -k AppleClamshellState -d 1)
if [[ $state != *'"AppleClamshellState" = Yes'* || $state != *'"AppleClamshellCausesSleep" = Yes'* ]]; then
  rm -f ~/Library/Caches/local.claude.lid-sleep.shut
  [[ -e $saved ]] && ~/bin/display-brightness $(<$saved) && rm -f $saved
  exit 0
fi
# cat here, since zsh -n opens the file of a top-level $(<file) though it runs no line.
hotspot_on && keep_on "the hotspot watcher, pid $(cat $awake)"
external_display && keep_on "an external display"
/usr/bin/pmset displaysleepnow
[[ -e ~/Library/Caches/local.claude.lid-sleep.shut ]] && exit 0
touch ~/Library/Caches/local.claude.lid-sleep.shut
holders=$(/usr/bin/pmset -g assertions | /usr/bin/grep -E 'NoDisplaySleepAssertion|PreventUserIdleDisplaySleep named')
print -r -- "$(date '+%F %T') lid shut, displays put to sleep; held awake by: ${${holders:-nothing}//$'\n'/ | }" >> ~/Library/Logs/lid-sleep.log
