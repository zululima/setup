#!/usr/bin/env bash

# Builds rustdesk-at-login.swift and runs it as a LaunchAgent at login, so RustDesk opens with its
# window hidden. It logs each run to ~/Library/Logs/rustdesk-at-login.log.
# Mac only; needs swiftc from Xcode or its command line tools. Run it again after changing the Swift
# file. It opens RustDesk right away too, unless RustDesk is already open.
#
#   install.sh               build, install and start the agent
#   install.sh --uninstall   stop and remove the agent; the log stays

set -eu

dir="$(cd "$(dirname "$0")" && pwd)"
label=local.claude.rustdesk-at-login
plist="$HOME/Library/LaunchAgents/$label.plist"
domain="gui/$(id -u)"
log="$HOME/Library/Logs/rustdesk-at-login.log"

launchctl bootout "$domain/$label" 2>/dev/null || true
if [ "${1:-}" = --uninstall ]; then
  rm -f "$plist" "$dir/rustdesk-at-login"
  exit 0
fi

swiftc -O -o "$dir/rustdesk-at-login" "$dir/rustdesk-at-login.swift"
mkdir -p "$HOME/Library/LaunchAgents"
cat >"$plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$label</string>
  <key>ProgramArguments</key>
  <array>
    <string>$dir/rustdesk-at-login</string>
  </array>
  <key>RunAtLoad</key>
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
