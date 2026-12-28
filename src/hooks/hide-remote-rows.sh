#!/usr/bin/env bash

# Claude Code hook for SessionStart and UserPromptSubmit. The desktop app lists every
# terminal transcript in ~/.claude/projects, those a file sync brings from another
# computer too. A session that Remote Control started already has a named row of its
# own, and its transcript adds a second one, under its first prompt, or "Untitled" on
# a computer that does not trust the folder. phone-sessions reopens such a session in
# tmux, on a socket named phone- and the start of its id. The app leaves out a
# transcript whose archived.json is dated later than its last change, so this writes
# one with a far date. Claude Code takes that mark off at the session's second
# prompt, just before the prompt hooks run, so each prompt puts it back. A mark that
# anything else wrote stays.

set -u
[ "${CLAUDE_CODE_ENVIRONMENT_KIND:-}" = bridge ] || [[ ${TMUX:-} == */phone-????????,* ]] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

input="$(cat)"
session="$(jq -r '.session_id // ""' <<<"$input" 2>/dev/null)"
transcript="$(jq -r '.transcript_path // ""' <<<"$input" 2>/dev/null)"
case "$session" in "" | *[^A-Za-z0-9_-]*) exit 0 ;; esac
case "$transcript" in /*"/$session"*) ;; *) exit 0 ;; esac

folder="${transcript%%"/$session"*}/$session"
mark="$folder/archived.json"
if [ -e "$mark" ]; then
  jq -e '.archived == false and .by == "cli"' "$mark" >/dev/null 2>&1 || exit 0
fi
mkdir -p "$folder" 2>/dev/null &&
  printf '%s' '{"archived":true,"at":"2099-12-31T23:59:59.000Z","by":"sdk"}' 2>/dev/null >"$mark"
exit 0
