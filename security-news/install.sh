#!/usr/bin/env bash

# Runs ~/.claude/hooks/security-news.sh --fetch every 15 minutes, so the hook of
# the same name, set in settings.json for UserPromptSubmit, finds the security
# news of the software on your list already fetched at the next prompt. The first
# run builds the program, which needs Rust 1.88 or newer. On macOS a LaunchAgent,
# logging to ~/Library/Logs/claude-security-news.log; on Linux a systemd user
# timer, logging to the journal.
#
#   install.sh               install and start it
#   install.sh --uninstall   stop and remove it; the cache stays

set -eu

script="$HOME/.claude/hooks/security-news.sh"

if [ "$(uname -s)" = Linux ]; then
  units="$HOME/.config/systemd/user"
  systemctl --user disable --now claude-security-news.timer 2>/dev/null || true
  if [ "${1:-}" = --uninstall ]; then
    rm -f "$units/claude-security-news.service" "$units/claude-security-news.timer"
    systemctl --user daemon-reload
    exit 0
  fi
  mkdir -p "$units"
  cat >"$units/claude-security-news.service" <<UNIT
[Unit]
Description=Fetch security news for the software on your list

[Service]
Type=oneshot
ExecStart=/bin/bash "$script" --fetch
UNIT
  cat >"$units/claude-security-news.timer" <<UNIT
[Unit]
Description=Fetch security news every 15 minutes

[Timer]
OnCalendar=*:0/15
OnStartupSec=2min
Persistent=true

[Install]
WantedBy=timers.target
UNIT
  systemctl --user daemon-reload
  systemctl --user enable --now claude-security-news.timer
  systemctl --user start claude-security-news.service
  exit 0
fi

label=local.claude.security-news
plist="$HOME/Library/LaunchAgents/$label.plist"
domain="gui/$(id -u)"
log="$HOME/Library/Logs/claude-security-news.log"

launchctl bootout "$domain/$label" 2>/dev/null || true
if [ "${1:-}" = --uninstall ]; then
  rm -f "$plist"
  exit 0
fi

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
    <string>/bin/bash</string>
    <string>$script</string>
    <string>--fetch</string>
  </array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key>
    <string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin</string>
  </dict>
  <key>StartInterval</key>
  <integer>900</integer>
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
PLIST
plutil -lint -s "$plist"

# A bootout can still be settling, and bootstrap then fails with error 5.
for _ in 1 2 3 4 5; do
  launchctl bootstrap "$domain" "$plist" 2>/dev/null && exit 0
  sleep 1
done
launchctl bootstrap "$domain" "$plist"
