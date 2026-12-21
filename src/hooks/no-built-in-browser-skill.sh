#!/usr/bin/env bash

# Claude Code PreToolUse hook for Skill. Refuses the desktop app's
# anthropic-skills:built-in-browser skill, which teaches the built-in browser
# pane whose mcp__Claude_Browser tools settings.json denies. skillOverrides
# cannot hide a plugin skill, so it stays listed, and a session that picks it
# is sent to the chrome skill instead.

set -u

command -v jq >/dev/null 2>&1 || exit 0
skill="$(jq -r '.tool_input.skill // empty' 2>/dev/null)" || exit 0
case "$skill" in anthropic-skills:built-in-browser | built-in-browser) ;; *) exit 0 ;; esac

cat >&2 <<'MSG'
Refused by ~/.claude/hooks/no-built-in-browser-skill.sh: browser work runs in
Claude in Chrome, never in the desktop app's built-in browser pane, whose
mcp__Claude_Browser tools settings.json denies. Load the chrome skill and take
the browser step there.
MSG
exit 2
