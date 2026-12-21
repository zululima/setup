#!/usr/bin/env bash

# Builds display-maximise.swift and runs it as a LaunchAgent at login, so each maximised window fills
# its screen again once a display has been connected. It logs each run to
# ~/Library/Logs/display-maximise.log.
# Mac only; needs swiftc from Xcode or its command line tools. Run it again after changing the Swift
# file.
#
# Moving windows needs Accessibility permission, which macOS ties to the signature. It signs with the
# code signing identity named on the one line of signing-identity beside this script, so a rebuild
# keeps the permission, or ad hoc without that file, so each rebuild asks again.
#
#   install.sh               build, install and start the agent
#   install.sh --uninstall   stop and remove the agent; the log stays

set -eu

dir="$(cd "$(dirname "$0")" && pwd)"
label=local.claude.display-maximise
plist="$HOME/Library/LaunchAgents/$label.plist"
domain="gui/$(id -u)"
log="$HOME/Library/Logs/display-maximise.log"

launchctl bootout "$domain/$label" 2>/dev/null || true
if [ "${1:-}" = --uninstall ]; then
  rm -f "$plist" "$dir/display-maximise"
  exit 0
fi

swiftc -O -o "$dir/display-maximise" "$dir/display-maximise.swift"
identity=-
if [ -s "$dir/signing-identity" ]; then
  identity="$(head -n 1 "$dir/signing-identity")"
fi
codesign --force --sign "$identity" --identifier "$label" --timestamp=none "$dir/display-maximise"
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
    <string>$dir/display-maximise</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <dict>
    <key>SuccessfulExit</key>
    <false/>
  </dict>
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
