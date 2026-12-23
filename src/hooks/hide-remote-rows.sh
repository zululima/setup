#!/usr/bin/env bash

# Claude Code hook for SessionStart. The desktop app on a Mac lists every terminal
# transcript in ~/.claude/projects, those a file sync brings from a Linux computer
# too. A session that Remote Control started there already has a named row of its
# own, and its transcript adds a second one that reads "Untitled" and opens empty,
# since the Mac does not trust the other computer's folder. The app leaves out a
# transcript whose archived.json is dated later than its last change, so this
# writes one with a far date. Not on a Mac, where the app can open the transcript.

set -u
[ "${CLAUDE_CODE_ENVIRONMENT_KIND:-}" = bridge ] || exit 0
[ "$(uname)" = Linux ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

input="$(cat)"
session="$(jq -r '.session_id // ""' <<<"$input" 2>/dev/null)"
transcript="$(jq -r '.transcript_path // ""' <<<"$input" 2>/dev/null)"
case "$session" in "" | *[^A-Za-z0-9_-]*) exit 0 ;; esac
case "$transcript" in /*"/$session"*) ;; *) exit 0 ;; esac

folder="${transcript%%"/$session"*}/$session"
[ -e "$folder/archived.json" ] && exit 0
mkdir -p "$folder" 2>/dev/null &&
  printf '%s' '{"archived":true,"at":"2099-12-31T23:59:59.000Z","by":"sdk"}' 2>/dev/null >"$folder/archived.json"
exit 0
