#!/bin/bash
# Good night on a KDE Plasma 6 Wayland desktop: every Philips Hue light the bridge reports on goes
# off, the RAM lights go off, and every screen is covered in black but stays powered, so Chrome
# and the rest go on working. Chrome draws nothing while its window is minimised, which is how
# chrome-background.sh hides the one Claude uses, so that window is up behind the black.
#   gn.sh start    starts the night as the user unit gn, so it outlives the session that starts it
#   gn.sh back     ends it now and turns the RGB lights back on
#   gn.sh status   says whether it runs, and what it logged
# The first key press or mouse move from 05:00 on ends the night: the cover goes and the RGB lights
# come back, which are the RAM lights and the Hue lights that show colours. So does a gm, wake up,
# good morning or huomenta typed to Claude Code on any computer that syncs ~/.claude/prompt-log,
# except that the cover waits for a touch and the Hue lights stay off while the phone is out. Input
# before 05:00 only lifts the cover, which is back after 5 minutes without any. A gn typed between
# 05:00 and 20:00 is a nap, which any input ends.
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

ram() {
  local why
  if why=$(systemctl --no-ask-password start "ram-lights-$1.service" 2>&1); then
    say "RAM lights $1"
  else
    say "RAM lights not switched $1: ${why%%$'\n'*}"
  fi
}

phone_out() {
  [ -e "$away_file" ] && [ $(( $(date +%s) - $(stat -c %Y "$away_file") )) -le 180 ]
}

# Lights back. With "gm" the person may be typing somewhere else, so an empty home stays dark and
# the watcher for the phone lights it at the return.
wake() {
  say "awake: $1"
  rm -f "$guard"
  if [ "${2:-}" = gm ] && phone_out; then
    say "the phone is out, Hue lights left off"
    rm -f "$lit"
  else
    lights_on
  fi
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

# The window chrome-background.sh hides is the one Chrome window left out of the taskbar.
hidden_chrome() {
  cat >"$run/gn-chrome.js"
  timeout 5 "$HOME/.claude/hooks/kwin-run.sh" "$run/gn-chrome.js" gn-chrome
}

chrome_up() {
  hidden_chrome <<'EOF'
const show = w => { if (w.skipTaskbar && /chrom/i.test(w.resourceClass)) w.minimized = false; };
const watch = w => {
  show(w);
  w.minimizedChanged.connect(() => show(w));
  w.skipTaskbarChanged.connect(() => show(w));
};
workspace.windowList().forEach(watch);
workspace.windowAdded.connect(watch);
EOF
}

chrome_down() {
  hidden_chrome <<'EOF'
for (const w of workspace.windowList())
  if (w.skipTaskbar && /chrom/i.test(w.resourceClass)) w.minimized = true;
EOF
}

cover_on() {
  [ -s "$run/gn-cover.qml" ] || cover_qml >"$run/gn-cover.qml"
  QT_QPA_PLATFORM=wayland setpriv --pdeathsig TERM qml6 "$run/gn-cover.qml" &
  cover=$!
  say "screens covered"
  sleep 1
  chrome_up || say "KWin did not answer, so a minimised Chrome stays minimised"
}

cover_off() {
  [ -n "${cover:-}" ] || return 0
  chrome_down
  kill "$cover" 2>/dev/null
  wait "$cover" 2>/dev/null
  cover=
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

night() {
  local hour now line got input=0 failures=0 idle_since=0 lights_back=0 next_look=0
  # Without a way to see input, a cover could not be lifted.
  [ -x "$idle_events" ] || { say "no $idle_events, so no cover"; lights_off; ram off; exit 1; }
  hour=$(date +%-H)
  if [ "$hour" -ge 20 ]; then
    until=$(date -d 'tomorrow 05:00' +%s)
  elif [ "$hour" -lt 5 ]; then
    until=$(date -d 'today 05:00' +%s)
  else
    until=$(date +%s)
  fi
  until=${GN_UNTIL:-$until}
  echo $(( until + 7 * 3600 )) >"$guard"
  trap 'cover_off; exit 0' TERM INT

  # Plasma turns the screens off on idle unless something holds them on.
  setpriv --pdeathsig TERM kde-inhibit --power --screenSaver sleep infinity &
  cover_on
  lights_off &
  ram off
  watch_input

  while :; do
    got=0
    read -r -t 10 -u 3 line || got=$?
    now=$(date +%s)
    if [ "$got" = 0 ] && [ "$line" = resumed ]; then
      input=1
      if [ "$now" -ge "$until" ]; then
        cover_off
        [ "$lights_back" = 1 ] || wake "input at the desktop"
        exit 0
      fi
      [ -z "$cover" ] || say "input before the morning"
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
        exit 1
      fi
      sleep 5
      watch_input
    fi
    if [ -z "$cover" ] && [ "$input" = 0 ] && [ $(( now - idle_since )) -ge "$recover" ]; then
      cover_on
    elif [ -n "$cover" ] && ! kill -0 "$cover" 2>/dev/null; then
      say "the cover ended by itself"
      cover_on
    fi
    if [ "$lights_back" = 0 ] && [ "$now" -ge "$until" ] && [ "$now" -ge "$next_look" ]; then
      next_look=$(( now + 30 ))
      if greeted; then
        wake "a morning greeting to Claude" gm
        lights_back=1
      fi
    fi
  done
}

case ${1:-} in
  start)
    if systemctl --user -q is-active gn; then echo "gn runs already"; exit 0; fi
    systemd-run --user --quiet --collect --unit=gn -p PartOf=graphical-session.target \
      "$(realpath "$0")" night && echo "gn started"
    ;;
  night) night ;;
  back)
    systemctl --user stop gn 2>/dev/null
    wake "gn back"
    ;;
  status)
    systemctl --user is-active gn
    journalctl --user -u gn --since -24h --no-pager -o cat
    ;;
  *) sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac
