#!/usr/bin/env bash

# Registers host.py as the native messaging host cookie_bridge for this
# user's Firefox and Chrome, and on Linux for Chromium too.

set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
firefox="$HOME/Library/Application Support/Mozilla/NativeMessagingHosts"
chromes=("$HOME/Library/Application Support/Google/Chrome/NativeMessagingHosts")
as_root=()
if [ "$(uname)" = Linux ]; then
  # Firefox reads per-user host files only from ~/.mozilla, and once that
  # folder exists it looks for profiles there instead of ~/.config/mozilla.
  firefox=/usr/lib/mozilla/native-messaging-hosts
  chromes=("$HOME/.config/google-chrome/NativeMessagingHosts"
    "$HOME/.config/chromium/NativeMessagingHosts")
  as_root=(sudo)
fi
chmod +x "$here/host.py"

${as_root[@]+"${as_root[@]}"} mkdir -p "$firefox"
jq -n --arg path "$here/host.py" '{
  name: "cookie_bridge",
  description: "Carries cookies from Firefox to Chrome",
  path: $path,
  type: "stdio",
  allowed_extensions: ["@cookie-bridge-4"]
}' | ${as_root[@]+"${as_root[@]}"} tee "$firefox/cookie_bridge.json" >/dev/null
echo "Firefox: $firefox/cookie_bridge.json"

for chrome in "${chromes[@]}"; do
  mkdir -p "$chrome"
  jq -n --arg path "$here/host.py" '{
    name: "cookie_bridge",
    description: "Carries cookies from Firefox to Chrome",
    path: $path,
    type: "stdio",
    allowed_origins: ["chrome-extension://nfmleafihdmlbbicigphhimalkigafcl/"]
  }' > "$chrome/cookie_bridge.json"
  echo "Chrome: $chrome/cookie_bridge.json"
done
