#!/bin/bash
# Good night on a KDE Plasma 6 Wayland desktop: every Philips Hue light the bridge reports on goes
# off, the RAM lights go off, and every screen is covered in black but stays powered, so Chrome
# and the rest go on working. Once every Claude Code session here is done and Firefox has finished
# its downloads, the machine powers off.
#   gn.sh start    starts the night as the user unit gn, so it outlives the session that starts it
#   gn.sh daydream the same night with no power-off, as the user unit daydream, in place of a gn
#                  that runs; ~/.local/bin/daydream runs it from a terminal
#   gn.sh away     the same black and dark RAM for an empty home, as the user unit gn-away, with no
#                  power-off
#   gn.sh back     ends any of them now and turns the RGB lights back on
#   gn.sh status   says which one runs, and what they logged
# The power-off comes once sessions-at-work.sh and downloads-at-work.sh beside this file have listed
# nothing, and nobody has touched the desktop, for 10 minutes on end, so a pause between two turns
# does not count as the end. It has no time limit: a dream run keeps the machine on until it ends.
# poweroff-after.sh of the cachyos skill closes Steam first.
# The first key press or mouse move from 05:00 on ends the night with no power-off: the cover goes
# and the RGB lights come back, which are the RAM lights and the Hue lights that show colours. So
# does a gm, wake up, good morning or huomenta typed to Claude Code on any computer that syncs
# ~/.claude/prompt-log, except that the cover waits for a touch and the Hue lights stay off while
# the phone is out. Input before 05:00 only lifts the cover, which is back after 5 minutes without
# any. A gn typed between 05:00 and 20:00 has its morning 10 minutes later, so the touches of
# somebody leaving the desk do not end it.
# away is for a watcher that sees the phone leave the home Wi-Fi. The watcher switches the Hue
# lights itself and touches ~/.local/state/claude-presence/away at least every 3 minutes until the
# phone is back, which ends away. The cover comes after a minute without input, and input lifts it
# until 15 minutes have passed without any. A night that runs already goes on in place of away.
# Screenshots and screen sharing see the desktop without the cover, so Claude can still look at it.
# Hue settings come from ~/.config/hue-strip/env. The RAM lights are the system units
# ram-lights-off and ram-lights-on. idle-events comes from plasma-undim in
# https://github.com/zululima/arch-desktop. A watcher that switches the lights on by itself leaves
# them alone until the time in $XDG_RUNTIME_DIR/gn-until, in epoch seconds.

set -u
run=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
lit=$run/gn-lights
guard=$run/gn-until
idle_events=${IDLE_EVENTS:-$HOME/.local/bin/idle-events}
prompt_log=${PROMPT_LOG_DIR:-$HOME/.claude/prompt-log}
away_file=${AWAY_FILE:-$HOME/.local/state/claude-presence/away}
recover=${GN_RECOVER:-300}
away_first=${AWAY_FIRST:-60}
away_recover=${AWAY_RECOVER:-900}
quiet=${GN_QUIET:-600}
at_work=${AT_WORK:-$HOME/.claude/skills/gn/sessions-at-work.sh}
downloads=${DOWNLOADS:-$HOME/.claude/skills/gn/downloads-at-work.sh}
poweroff=${POWEROFF:-$HOME/.claude/skills/cachyos/poweroff-after.sh}
kwin_run=${KWIN_RUN:-$HOME/.claude/hooks/kwin-run.sh}
never=9999999999

say() { echo "$*"; }

hue_env() {
  . "${HUE_ENV:-$HOME/.config/hue-strip/env}" 2>/dev/null || return 1
  api="http://$HUE_BRIDGE/api/$HUE_KEY/lights"
}

switch() {
  local i
  for i in 1 2 3 4 5; do
    if curl -s -m 5 -X PUT "$api/$1/state" -d "{\"on\":$2}" | grep -q '"success"'; then
      say "light $1 $([ "$2" = true ] && echo on || echo off)"
      return 0
    fi
    sleep 2
  done
  say "light $1: no answer from the bridge"
  return 1
}

# Remembers only the lights that show colours, since the white ones stay off after the night.
lights_off() {
  local reply='' i id colour
  hue_env || { say "no Hue settings"; return; }
  for i in 1 2 3 4 5; do
    reply=$(curl -s -m 5 "$api")
    jq -e 'type == "object"' <<<"$reply" >/dev/null 2>&1 && break
    reply=
    sleep 2
  done
  [ -n "$reply" ] || { say "no light list from the bridge"; return; }
  while IFS=$'\t' read -r id colour; do
    [ "$colour" = true ] && echo "$id" >>"$lit"
    switch "$id" false
  done < <(jq -r 'to_entries[] | select(.value.state.on and .value.state.reachable)
    | [.key, (.value.type | test("color light"; "i"))] | @tsv' <<<"$reply")
}

lights_on() {
  local id failed=''
  [ -s "$lit" ] || { say "no Hue light to turn back on"; return; }
  hue_env || return
  for id in $(sort -u "$lit"); do switch "$id" true || failed+="$id"$'\n'; done
  if [ -n "$failed" ]; then printf %s "$failed" >"$lit"; else rm -f "$lit"; fi
}

# ram-lights-on stops when a stick's name reads wrong, which no stick does every time.
ram() {
  local i why
  for i in 1 2 3 4 5; do
    if why=$(systemctl --no-ask-password start "ram-lights-$1.service" 2>&1); then
      say "RAM lights $1$([ "$i" = 1 ] || echo ", at try $i")"
      return
    fi
    sleep 3
  done
  say "RAM lights not switched $1 in $i tries: ${why%%$'\n'*}"
}

phone_out() {
  [ -e "$away_file" ] && [ $(( $(date +%s) - $(stat -c %Y "$away_file") )) -le 180 ]
}

# Lights back. With "gm" the person may be typing somewhere else, so an empty home stays dark
# until the phone returns: the watcher lights the Hue lights then, and away the RAM.
wake() {
  say "awake: $1"
  rm -f "$guard"
  if [ "${2:-}" = gm ] && phone_out; then
    say "the phone is out, lights left off"
    rm -f "$lit"
    return 1
  fi
  lights_on
  ram on
}

cover_qml() {
  cat <<'EOF'
import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

Instantiator {
    model: Qt.application.screens
    delegate: Window {
        required property var modelData
        // Without the screen's own geometry, Qt puts the layer surface on the first screen.
        screen: modelData
        x: modelData.virtualX
        y: modelData.virtualY
        width: modelData.width
        height: modelData.height
        visible: false
        color: "black"
        LayerShell.Window.scope: "gn"
        LayerShell.Window.layer: LayerShell.Window.LayerOverlay
        LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
            | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
        LayerShell.Window.exclusionZone: -1
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
        LayerShell.Window.activateOnShow: false
        Component.onCompleted: visible = true
        MouseArea { anchors.fill: parent; cursorShape: Qt.BlankCursor }
    }
}
EOF
}

# KWin leaves a window out of captures only when a script asks it to, and the script stays loaded
# for the window of a screen that is plugged in later.
cover_uncaptured() {
  [ -x "$kwin_run" ] || return 0
  cat >"$run/gn-cover.js" <<EOF
function leaveOut(w) { if (w.pid === $cover) w.excludeFromCapture = true; }
workspace.windowList().forEach(leaveOut);
workspace.windowAdded.connect(leaveOut);
EOF
  "$kwin_run" "$run/gn-cover.js" gn-cover || say "KWin refused the script: captures are black"
}

cover_on() {
  [ -s "$run/gn-cover.qml" ] || cover_qml >"$run/gn-cover.qml"
  QT_QPA_PLATFORM=wayland setpriv --pdeathsig TERM qml6 "$run/gn-cover.qml" &
  cover=$!
  cover_uncaptured
  say "screens covered"
}

cover_off() {
  [ -n "${cover:-}" ] || return 0
  kill "$cover" 2>/dev/null
  wait "$cover" 2>/dev/null
  cover=
  busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s gn-cover \
    >/dev/null 2>&1
  say "screens back"
}

watch_input() {
  exec 3< <(exec setpriv --pdeathsig TERM "$idle_events" 5)
}

greeted() {
  find "$prompt_log" -name '*.jsonl' -newermt "@$until" -exec cat {} + 2>/dev/null |
    jq -e -n --argjson since "$until" '
      [inputs | select((.prompt | type) == "string" and (.timestamp | fromdateiso8601) >= $since)
        | .prompt | gsub("<system-reminder>[\\s\\S]*?</system-reminder>"; "")
        | select(test("\\A\\s*(gm|wake up|good morning|(hyvää )?huomenta)[.!]*\\s*\\z"; "i"))]
      | length > 0' >/dev/null 2>&1
}

# From here on only the phone's return ends the run.
stay_away() {
  mode=away
  until=$never
  cover_after=$away_recover
}

# A check that fails counts as work, so it never leads to a power-off.
working() {
  local names files
  names=$("$at_work" 2>/dev/null) || names="a check of the sessions that failed"
  files=$("$downloads" 2>/dev/null) || files="a check of the downloads that failed"
  printf '%s\n' "$names" "$files" | sed '/^$/d' | paste -sd ';' | sed 's/;/; /g'
}

# Comes back only when the machine is still on 2 minutes later.
power_off() {
  say "every session and download is done, powering off"
  "$poweroff" 0
  sleep "${GN_OFF_WAIT:-120}"
  say "the machine is still on"
}

night_until() {
  local hour
  hour=$(date +%-H)
  if [ "$hour" -ge 20 ]; then
    date -d 'tomorrow 05:00' +%s
  elif [ "$hour" -lt 5 ]; then
    date -d 'today 05:00' +%s
  else
    date -d '10 minutes' +%s
  fi
}

# Runs the black for the mode night or away. A night with stay-on after it never powers off.
black() {
  local mode=$1 stay_on=${2:-}
  local now line got input=0 failures=0 idle_since=0 lights_back=0 next_look=0
  local names='' told='' next_check=0 busy_at
  busy_at=$(date +%s)
  # Without a way to see input, a cover could not be lifted.
  if [ ! -x "$idle_events" ]; then
    say "no $idle_events, so no cover"
    [ "$mode" != night ] || lights_off
    ram off
    exit 1
  fi
  cover=
  trap 'cover_off; exit 0' TERM INT

  # Plasma turns the screens off on idle unless something holds them on.
  setpriv --pdeathsig TERM kde-inhibit --power --screenSaver sleep infinity &
  if [ "$mode" = away ]; then
    say "nobody home"
    stay_away
    # The phone can drop off the Wi-Fi with its owner at the desk, so the screens wait for a
    # minute without input.
    cover_after=$away_first
    input=1
  else
    until=${GN_UNTIL:-$(night_until)}
    cover_after=$recover
    echo $(( until + 7 * 3600 )) >"$guard"
    cover_on
    lights_off &
  fi
  ram off
  watch_input

  while :; do
    if [ "$mode" = away ] && ! phone_out; then
      say "the phone is home"
      cover_off
      ram on
      exit 0
    fi
    got=0
    read -r -t 10 -u 3 line || got=$?
    now=$(date +%s)
    if [ "$got" = 0 ] && [ "$line" = resumed ]; then
      input=1
      busy_at=$now
      [ "$mode" != away ] || cover_after=$away_recover
      if [ "$now" -ge "$until" ]; then
        cover_off
        [ "$lights_back" = 1 ] || wake "input at the desktop"
        exit 0
      fi
      [ -z "$cover" ] || say "input at the desktop"
      cover_off
    elif [ "$got" = 0 ]; then
      input=0
      idle_since=$now
      failures=0
    elif [ "$got" -le 128 ]; then
      failures=$(( failures + 1 ))
      if [ "$failures" -gt 3 ]; then
        say "idle-events keeps ending, so the cover goes"
        cover_off
        [ "$mode" = night ] || ram on
        exit 1
      fi
      sleep 5
      watch_input
    fi
    if [ -z "$cover" ] && [ "$input" = 0 ] && [ $(( now - idle_since )) -ge "$cover_after" ]; then
      cover_on
    elif [ -n "$cover" ] && ! kill -0 "$cover" 2>/dev/null; then
      say "the cover ended by itself"
      cover_on
    fi
    if [ "$lights_back" = 0 ] && [ "$now" -ge "$until" ] && [ "$now" -ge "$next_look" ]; then
      next_look=$(( now + 30 ))
      if greeted; then
        if wake "a morning greeting to Claude" gm; then lights_back=1; else stay_away; fi
      fi
    fi
    if [ "$mode" = night ] && [ -z "$stay_on" ] && [ "$lights_back" = 0 ] &&
      [ "$now" -ge "$next_check" ]; then
      next_check=$(( now + 30 ))
      names=$(working)
      [ -z "$names" ] || [ "$names" = "$told" ] || say "at work: $names"
      told=$names
      if [ -n "$names" ] || [ "$input" = 1 ]; then
        busy_at=$now
      elif [ $(( now - busy_at )) -ge "$quiet" ]; then
        power_off
        busy_at=$(date +%s)
      fi
    fi
  done
}

case ${1:-} in
  start)
    if systemctl --user -q is-active gn; then echo "gn runs already"; exit 0; fi
    systemctl --user stop daydream gn-away 2>/dev/null
    systemd-run --user --quiet --collect --unit=gn -p PartOf=graphical-session.target \
      "$(realpath "$0")" night && echo "gn started"
    ;;
  daydream)
    # One that runs starts over, so typing it again covers the screens at once.
    systemctl --user stop gn daydream gn-away 2>/dev/null
    systemd-run --user --quiet --collect --unit=daydream -p PartOf=graphical-session.target \
      "$(realpath "$0")" stay-on && echo "daydream started"
    ;;
  away)
    for unit in gn daydream gn-away; do
      if systemctl --user -q is-active $unit; then echo "$unit runs already"; exit 0; fi
    done
    phone_out || { echo "$away_file is not fresh, so the phone counts as home"; exit 1; }
    systemd-run --user --quiet --collect --unit=gn-away -p PartOf=graphical-session.target \
      "$(realpath "$0")" empty-home && echo "gn-away started"
    ;;
  night) black night ;;
  stay-on) black night stay-on ;;
  empty-home) black away ;;
  back)
    systemctl --user stop gn daydream gn-away 2>/dev/null
    wake "gn back"
    ;;
  status)
    for unit in gn daydream gn-away; do echo "$unit $(systemctl --user is-active $unit)"; done
    journalctl --user -u gn -u daydream -u gn-away --since -24h --no-pager -o cat
    ;;
  *) sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac
