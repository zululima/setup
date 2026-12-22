#!/usr/bin/env bash

# Closes the Claude desktop app's "Claude archived" and "Claude moved to top level" banners from
# every login on.
# Run it again after moving this folder or changing a file in it.
#
# Linux with KDE Plasma: runs close-archive-banners.sh as the systemd user service
# close-archive-banners with the graphical session, logging to its journal.
#
# macOS: builds close-archive-banners.swift and runs it as a LaunchAgent, logging to
# ~/Library/Logs/close-archive-banners.log. Needs swiftc from Xcode or its command line tools.
# Closing a banner needs Accessibility permission for the whole Mac, which macOS ties to the
# signature. It signs with the code signing identity named on the one line of signing-identity
# beside this script, so a rebuild keeps the permission, or ad hoc without that file, so each
# rebuild asks again.
#
#   install.sh               install and start it
#   install.sh --uninstall   stop and remove it

set -eu

dir="$(cd "$(dirname "$0")" && pwd)"

install_linux() {
  unit="$HOME/.config/systemd/user/close-archive-banners.service"

  systemctl --user disable --now close-archive-banners.service 2>/dev/null || true
  if [ "${1:-}" = --uninstall ]; then
    rm -f "$unit"
    systemctl --user daemon-reload
    exit 0
  fi

  mkdir -p "$(dirname "$unit")"
  cat >"$unit" <<EOF
[Unit]
Description=Close the Claude desktop app's archive and top level banners as they arrive
PartOf=graphical-session.target
After=graphical-session.target

[Service]
ExecStart="$dir/close-archive-banners.sh"
Restart=always
RestartSec=5

[Install]
WantedBy=graphical-session.target
EOF
  systemctl --user daemon-reload
  systemctl --user enable --now close-archive-banners.service
}

install_mac() {
  label=local.claude.close-archive-banners
  plist="$HOME/Library/LaunchAgents/$label.plist"
  domain="gui/$(id -u)"
  log="$HOME/Library/Logs/close-archive-banners.log"
  program="$dir/close-archive-banners"

  launchctl bootout "$domain/$label" 2>/dev/null || true
  if [ "${1:-}" = --uninstall ]; then
    rm -f "$plist" "$program"
    exit 0
  fi

  swiftc -O -o "$program" "$program.swift"
  identity=-
  if [ -s "$dir/signing-identity" ]; then
    identity="$(head -n 1 "$dir/signing-identity")"
  fi
  codesign --force --sign "$identity" --identifier "$label" --timestamp=none "$program"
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
    <string>$program</string>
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
PLIST
  plutil -lint -s "$plist"

  # A bootout can still be settling, and bootstrap then fails with error 5.
  for _ in 1 2 3 4 5; do
    launchctl bootstrap "$domain" "$plist" 2>/dev/null && exit 0
    sleep 1
  done
  launchctl bootstrap "$domain" "$plist"
}

case "$(uname -s)" in
  Linux) install_linux "$@" ;;
  Darwin) install_mac "$@" ;;
  *)
    echo "install: close-archive-banners runs on macOS and on Linux with KDE Plasma only" >&2
    exit 1
    ;;
esac
