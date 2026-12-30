#!/usr/bin/env bash

# Builds shot-relay.swift and runs it as a LaunchAgent, which moves every picture and video the
# iPhone's shortcuts save in iCloud Drive > Shortcuts > iphone-shots into ~/Misc/iphone-shots, a
# Syncthing folder, so another computer without iCloud gets them too and iCloud Drive keeps none.
# It also copies the iPhone's work mode, on or off, to the file the away-push mod reads.
# It logs each move to ~/Library/Logs/shot-relay.log. Mac only; needs swiftc from Xcode or its
# command line tools. Run it again after changing the Swift file.
#
# macOS asks once whether shot-relay may read iCloud Drive, and ties the answer to the signature.
# It signs with the code signing identity named on the one line of signing-identity beside this
# script, so a rebuild keeps the permission, or ad hoc without that file, so each rebuild asks again.
#
#   install.sh               build, install and start the agent
#   install.sh --uninstall   stop and remove the agent; the log and ~/Misc/iphone-shots stay

set -eu

dir="$(cd "$(dirname "$0")" && pwd)"
label=local.claude.shot-relay
plist="$HOME/Library/LaunchAgents/$label.plist"
domain="gui/$(id -u)"
log="$HOME/Library/Logs/shot-relay.log"
shortcuts="$HOME/Library/Mobile Documents/iCloud~is~workflow~my~workflows/Documents"

launchctl bootout "$domain/$label" 2>/dev/null || true
if [ "${1:-}" = --uninstall ]; then
  rm -f "$plist" "$dir/shot-relay"
  exit 0
fi

swiftc -O -o "$dir/shot-relay" "$dir/shot-relay.swift"
identity=-
if [ -s "$dir/signing-identity" ]; then
  identity="$(head -n 1 "$dir/signing-identity")"
fi
codesign --force --sign "$identity" --identifier "$label" --timestamp=none "$dir/shot-relay"
chmod +x "$dir/shot-relay.sh"
mkdir -p "$HOME/Library/LaunchAgents"
cat >"$plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$label</string>
  <key>ProgramArguments</key>
  <array>
    <string>$dir/shot-relay</string>
  </array>
  <key>WatchPaths</key>
  <array>
    <string>$shortcuts/iphone-shots</string>
    <string>$shortcuts/state</string>
  </array>
  <key>StartInterval</key>
  <integer>600</integer>
  <key>RunAtLoad</key>
  <true/>
  <key>ProcessType</key>
  <string>Background</string>
  <key>StandardOutPath</key>
  <string>$log</string>
  <key>StandardErrorPath</key>
  <string>$log</string>
</dict>
</plist>
EOF
plutil -lint -s "$plist"

# A bootout can still be settling, and bootstrap then fails with error 5.
for _ in 1 2 3 4 5; do
  launchctl bootstrap "$domain" "$plist" 2>/dev/null && exit 0
  sleep 1
done
launchctl bootstrap "$domain" "$plist"
