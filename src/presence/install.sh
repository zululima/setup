#!/usr/bin/env bash

# Runs two programs at login. The first knows whether you are at this machine
# and keeps /tmp/claude-present-here while you are: on a Mac lock-listener.swift,
# built here with swiftc from Xcode or its command line tools, while the screen
# is unlocked, and on Linux with KDE Plasma lock-listener-kde.sh, while the
# screen is unlocked and a display is on, unless a program that knows you have
# left keeps ~/.local/state/claude-presence/away fresh. The second,
# share-presence.sh, tells your other machines through a synced folder,
# ~/Misc/.claude-presence unless CLAUDE_PRESENCE_SHARED names another, and keeps
# the marker file that CLAUDE_CLIENT_PRESENCE_FILE in settings.json names while
# you are at any of them, so pushes reach the phone only once you have left them
# all. With one machine the folder need not be synced. Run it again after
# changing the Swift file or a path. On a Mac they are LaunchAgents and log to
# ~/Library/Logs/claude-presence.log and claude-presence-share.log, and on Linux
# the systemd user services claude-presence and claude-presence-share, which log
# to the journal.
#
#   install.sh               build, install and start both
#   install.sh --uninstall   stop and remove both and their marker files

set -eu

dir="$(cd "$(dirname "$0")" && pwd)"
label=local.claude.presence
domain="gui/$(id -u)"
here=/tmp/claude-present-here
shared="${CLAUDE_PRESENCE_SHARED:-$HOME/Misc/.claude-presence}"
marker="$(jq -r '.env.CLAUDE_CLIENT_PRESENCE_FILE // empty' "$HOME/.claude/settings.json")"

if [ -z "$marker" ]; then
  echo "install: settings.json sets no CLAUDE_CLIENT_PRESENCE_FILE in env" >&2
  exit 1
fi
if [ "$marker" = "$here" ]; then
  echo "install: $here is this machine's own marker, name another in settings.json" >&2
  exit 1
fi

if [ "$(uname -s)" = Linux ]; then
  units="$HOME/.config/systemd/user"
  # In one command, a unit that is not installed yet would keep the other running.
  for unit in claude-presence-share claude-presence; do
    systemctl --user disable --now "$unit.service" 2>/dev/null || true
  done
  if [ "${1:-}" = --uninstall ]; then
    rm -f "${units:?}/claude-presence.service" "${units:?}/claude-presence-share.service"
    rm -f /tmp/claude-present-here "${marker:?}"
    systemctl --user daemon-reload
    exit 0
  fi
  mkdir -p "$units"
  cat >"$units/claude-presence.service" <<EOF
[Unit]
Description=Keep a file while the user is at this machine
PartOf=graphical-session.target
After=graphical-session.target

[Service]
ExecStart="$dir/lock-listener-kde.sh" "$here" "$HOME/.local/state/claude-presence/away"
Restart=always
RestartSec=5

[Install]
WantedBy=graphical-session.target
EOF
  # A target waits for each unit it wants that does not name it in After, a
  # cycle here, which systemd breaks at login by not starting this one.
  cat >"$units/claude-presence-share.service" <<EOF
[Unit]
Description=Keep the Claude Code presence file while the user is at any of their machines
PartOf=graphical-session.target
After=graphical-session.target claude-presence.service

[Service]
ExecStart="$dir/share-presence.sh" "$here" "$shared" "$marker"
Restart=always
RestartSec=5

[Install]
WantedBy=graphical-session.target
EOF
  systemctl --user daemon-reload
  systemctl --user enable --now claude-presence.service claude-presence-share.service
  exit 0
fi

agents="$HOME/Library/LaunchAgents"
launchctl bootout "$domain/$label-share" 2>/dev/null || true
launchctl bootout "$domain/$label" 2>/dev/null || true
if [ "${1:-}" = --uninstall ]; then
  rm -f "${agents:?}/${label:?}.plist" "${agents:?}/${label:?}-share.plist" "${dir:?}/lock-listener"
  rm -f /tmp/claude-present-here "${marker:?}"
  exit 0
fi

swiftc -O -o "$dir/lock-listener" "$dir/lock-listener.swift"
mkdir -p "$agents" "$HOME/Library/Logs"

# start <label> <log name> <program> <argument>...
start() {
  local name=$1 log="$HOME/Library/Logs/$2.log" plist="$agents/$1.plist" arg
  shift 2
  {
    cat <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$name</string>
  <key>ProgramArguments</key>
  <array>
EOF
    for arg in "$@"; do echo "    <string>$arg</string>"; done
    cat <<EOF
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>StandardOutPath</key>
  <string>$log</string>
  <key>StandardErrorPath</key>
  <string>$log</string>
</dict>
</plist>
EOF
  } >"$plist"
  plutil -lint -s "$plist"

  # A bootout can still be settling, and bootstrap then fails with error 5.
  for _ in 1 2 3 4 5; do
    launchctl bootstrap "$domain" "$plist" 2>/dev/null && return
    sleep 1
  done
  launchctl bootstrap "$domain" "$plist"
}

start "$label" claude-presence "$dir/lock-listener" "$here"
start "$label-share" claude-presence-share "$dir/share-presence.sh" "$here" "$shared" "$marker"
