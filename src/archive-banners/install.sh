#!/usr/bin/env bash

# Runs close-archive-banners.sh as the systemd user service
# close-archive-banners with the graphical session, logging to its journal.
# Linux with KDE Plasma only. Run it again after moving this folder.
#
#   install.sh               install and start the service
#   install.sh --uninstall   stop and remove the service

set -eu

if [ "$(uname -s)" != Linux ]; then
  echo "install: close-archive-banners runs on Linux with KDE Plasma only" >&2
  exit 1
fi

dir="$(cd "$(dirname "$0")" && pwd)"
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
Description=Close the Claude desktop app's "Claude archived" banners as they arrive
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
