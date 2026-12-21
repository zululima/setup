#!/usr/bin/env bash

# Claude Code PreToolUse hook for Workflow. Runs the dream simulation in
# ~/Projects/setup/src/test/dream-sim on a dream.js that a Workflow call starts by
# its path, and refuses the run while a check fails. A run started by the name
# dream, as the timers start it, goes through unchecked.

set -u

command -v jq >/dev/null 2>&1 || exit 0
command -v node >/dev/null 2>&1 || exit 0
input="$(cat)"
script="$(printf '%s' "$input" | jq -r '.tool_input.scriptPath // empty' 2>/dev/null)" || exit 0
case "$script" in */dream.js | dream.js) ;; *) exit 0 ;; esac
case "$script" in
  /*) ;;
  "~/"*) script="$HOME/${script#\~/}" ;;
  *) script="$(printf '%s' "$input" | jq -r '.cwd // empty')/$script" ;;
esac
checks="${DREAM_SIM_CHECKS:-$HOME/Projects/setup/src/test/dream-sim/checks.mjs}"
[ -n "${DREAM_SIM_CHECKS:-}" ] || [ -f "$checks" ] || checks="$HOME/Projects/setup/test/dream-sim/checks.mjs"
[ -f "$checks" ] && [ -f "$script" ] || exit 0

out="$(node "$checks" "$script" 2>&1)" && exit 0
{
  printf 'Refused by ~/.claude/hooks/dream-sim-gate.sh: the dream simulation fails on %s.\n' "$script"
  printf '%s\n' "$out" | grep -E '^[[:space:]]*FAIL' || printf '%s\n' "$out" | tail -n 5 | cut -c1-300
  echo "Fix the copy, or the check in ~/Projects/setup/src/test/dream-sim/checks.mjs when the change is meant, then start the run again."
} >&2
exit 2
