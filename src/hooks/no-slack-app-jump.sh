#!/usr/bin/env bash

# Claude Code PreToolUse hook for the Claude in Chrome tools that load an
# address, alone or inside browser_batch. It refuses a Slack workspace link,
# https://<workspace>.slack.com/archives/... or /messages/..., whose redirect
# page switches the user's Slack app to that channel, and gives the address
# that shows the same channel or message in the tab alone. A reply's link
# carries its thread in thread_ts, so the address opens that thread.

set -u

command -v jq >/dev/null 2>&1 || exit 0
jq '
  [.tool_input | .url?, (.actions[]?.input?.url?) | strings
    | capture("^(https?://)?[a-z0-9.-]+\\.slack\\.com/(archives|messages)/(?<channel>[^/?#]+)(/p(?<s>[0-9]{10})(?<us>[0-9]{6}))?(.*[?&]thread_ts=(?<thread>[0-9]+\\.[0-9]+))?"; "i")
    | (if .channel | test("^[CDG][A-Z0-9]{6,}$") then .channel else "<channel id>" end) as $id
    | (.thread // (if .s then "\(.s).\(.us)" else null end)) as $ts
    | "https://app.slack.com/client/<team id>/\($id)" + (if $ts then "/thread/\($id)-\($ts)" else "" end)]
  | unique
  | if . == [] then empty else {hookSpecificOutput: {hookEventName: "PreToolUse",
      permissionDecision: "deny", permissionDecisionReason: ("Refused by "
      + "~/.claude/hooks/no-slack-app-jump.sh: a Slack workspace link switches the Slack app of "
      + "the user to that channel while they work there. Make the call again with "
      + join(" and ") + " in its place. The team id, which starts with T, is in any "
      + "app.slack.com/client address loaded before. With none, load https://app.slack.com/client "
      + "and read it from the address the tab ends on.")}} end
' 2>/dev/null
exit 0
