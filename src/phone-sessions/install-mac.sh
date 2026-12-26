#!/usr/bin/env bash

# Runs phone-sessions-mac.sh on a Mac from every login on, as the LaunchAgent
# local.claude.phone-sessions, logging to ~/Library/Logs/phone-sessions.log. Needs tmux, and a
# Remote Control server that runs as the LaunchAgent local.claude.remote-control.
# Run it again after moving this folder or changing a file in it.
#
#   install-mac.sh               install and start it
#   install-mac.sh --uninstall   stop and remove it, leaving the open sessions running

set -eu

dir="$(cd "$(dirname "$0")" && pwd)"
label=local.claude.phone-sessions
plist="$HOME/Library/LaunchAgents/$label.plist"
domain="gui/$(id -u)"
log="$HOME/Library/Logs/phone-sessions.log"

[ "$(uname -s)" = Darwin ] || { echo "install-mac: on Linux, use phone-sessions.service" >&2; exit 1; }

launchctl bootout "$domain/$label" 2>/dev/null || true
if [ "${1:-}" = --uninstall ]; then
  rm -f "$plist"
  exit 0
fi

tmux="$(command -v tmux)" || { echo "install-mac: tmux is missing" >&2; exit 1; }
mkdir -p "$HOME/Library/LaunchAgents"
# AbandonProcessGroup keeps the reopened sessions running when this agent restarts.
cat >"$plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$label</string>
  <key>ProgramArguments</key>
  <array>
    <string>$dir/phone-sessions-mac.sh</string>
    <string>run</string>
  </array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key>
    <string>$HOME/.local/bin:$(dirname "$tmux"):/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
    <key>SHELL</key>
    <string>/bin/zsh</string>
    <key>LANG</key>
    <string>en_US.UTF-8</string>
  </dict>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>AbandonProcessGroup</key>
  <true/>
  <key>StandardOutPath</key>
  <string>$log</string>
  <key>StandardErrorPath</key>
  <string>$log</string>
</dict>
</plist>
PLIST
plutil -lint -s "$plist"

# A bootout can still be settling, and bootstrap then fails with error 5.
for _ in 1 2 3 4 5; do
  launchctl bootstrap "$domain" "$plist" 2>/dev/null && exit 0
  sleep 1
done
launchctl bootstrap "$domain" "$plist"
