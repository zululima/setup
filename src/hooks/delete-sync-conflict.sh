#!/usr/bin/env bash

# Deletes copies that Syncthing kept of a file in the Claude Code configuration
# directory, named <name>.sync-conflict-<date>-<time>-<device>.<ext>, once
# sync-conflicts.sh has listed them and Claude has merged each into the file it
# is named after. It refuses every other path, so one allow rule for this script
# lets auto mode delete those copies and nothing else. Each copy goes to the
# trash where the system has one, through trash on macOS or gio on Linux.
#
#   delete-sync-conflict.sh <path>...
#
# Exits 0 when every named copy was deleted.

set -u

config="$(cd "${CLAUDE_CONFIG_DIR:-$HOME/.claude}" 2>/dev/null && pwd -P)" || {
  printf 'no configuration directory\n' >&2
  exit 2
}
[ $# -gt 0 ] || { sed -n '10p' "$0" >&2; exit 2; }

status=0
for arg in "$@"; do
  case "$arg" in "~/"*) arg="$HOME/${arg#"~/"}" ;; esac
  name="$(basename -- "$arg")"
  dir="$(cd "$(dirname -- "$arg")" 2>/dev/null && pwd -P)" || dir=""
  case "$dir/" in "$config"/*) ;; *) dir="" ;; esac
  case "$name" in *.sync-conflict-*) ;; *) dir="" ;; esac
  if [ -z "$dir" ] || [ -L "$dir/$name" ] || [ ! -f "$dir/$name" ]; then
    printf 'kept %s (not a sync-conflict copy in %s)\n' "$arg" "$config"
    status=1
    continue
  fi
  if command -v trash >/dev/null 2>&1 && trash "$dir/$name" 2>/dev/null; then
    printf 'trashed %s\n' "$dir/$name"
  elif command -v gio >/dev/null 2>&1 && gio trash "$dir/$name" 2>/dev/null; then
    printf 'trashed %s\n' "$dir/$name"
  elif rm -f -- "$dir/$name"; then
    printf 'deleted %s\n' "$dir/$name"
  else
    status=1
  fi
done
exit "$status"
