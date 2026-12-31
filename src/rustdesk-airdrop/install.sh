#!/usr/bin/env bash

# Builds rustdesk-airdrop.swift and runs it as a root service that starts with the Mac, since only
# root can turn a network link off. It asks for your password. The service runs a copy that only
# root can change. It logs each change to /var/log/rustdesk-airdrop.log. Mac only; needs swiftc from
# Xcode or its command line tools. Run it again after changing the Swift file.
#
# It signs with the code signing identity named on the one line of signing-identity beside this
# script, or ad hoc without that file.
#
#   install.sh               build, install and start the service
#   install.sh --uninstall   stop and remove the service; the log stays

set -eu

dir="$(cd "$(dirname "$0")" && pwd)"
label=local.claude.rustdesk-airdrop
tool="/Library/PrivilegedHelperTools/$label"
plist="/Library/LaunchDaemons/$label.plist"
held="/var/run/$label.held"
log="/var/log/rustdesk-airdrop.log"

build="$(mktemp -d)"
trap 'rm -rf "$build"' EXIT
if [ "${1:-}" != --uninstall ]; then
  swiftc -O -o "$build/$label" "$dir/rustdesk-airdrop.swift"
  identity=-
  if [ -s "$dir/signing-identity" ]; then
    identity="$(head -n 1 "$dir/signing-identity")"
  fi
  codesign --force --sign "$identity" --identifier "$label" --timestamp=none "$build/$label"
  cat >"$build/$label.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$label</string>
  <key>ProgramArguments</key>
  <array>
    <string>$tool</string>
    <string>$HOME/Library/Logs/RustDesk</string>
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
  plutil -lint -s "$build/$label.plist"
fi

sudo -v
if sudo launchctl print "system/$label" >/dev/null 2>&1; then
  sudo launchctl bootout "system/$label" || true
  for _ in $(seq 1 50); do
    sudo launchctl print "system/$label" >/dev/null 2>&1 || break
    sleep 0.2
  done
fi
# The service turns the link back on as it stops; this covers one that was killed.
if [ -e "$held" ]; then
  sudo ifconfig awdl0 up
  sudo rm -f "$held"
fi

if [ "${1:-}" = --uninstall ]; then
  sudo rm -f "$plist" "$tool"
  echo "Removed."
  exit 0
fi

sudo mkdir -p /Library/PrivilegedHelperTools
sudo install -o root -g wheel -m 755 "$build/$label" "$tool"
sudo install -o root -g wheel -m 644 "$build/$label.plist" "$plist"
sudo launchctl bootstrap system "$plist"
echo "Installed."
