#!/usr/bin/env bash

# Claude Code Notification hook, run with asyncRewake, so exit code 2 wakes the
# session with what this prints. The mod away-push hands its request over as a
# notification: a prompt a mod submits itself counts in the desktop app as one
# from another device, and with Remote Control on no reply gets a question box
# or its Ctrl+Enter or Cmd+Enter button until the user types there again
# (anthropics/claude-code#119702). A session woken by a hook keeps them.

set -u
command -v jq >/dev/null 2>&1 || exit 0
request="$(jq -r 'select(.notification_type == "plugin_notification" and .title == "away-push")
  | .message // "" | gsub("</?system-reminder>\\n?"; "")' 2>/dev/null)"
[ -n "$request" ] || exit 0
printf '%s\n' "$request" >&2
exit 2
