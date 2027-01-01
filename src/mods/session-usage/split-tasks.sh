#!/usr/bin/env bash

# Puts the Background tasks pane of the session with the given title under its Terminal pane, for the
# usage mod. Mac only. Builds split-tasks.swift on its first run and after each change to it, with
# swiftc from Xcode or its command line tools, and leaves with the program's exit code, 4 for not now.

set -eu

[ "$(uname)" = Darwin ] || exit 1
source="$(cd "$(dirname "$0")" && pwd)/split-tasks.swift"
program="$HOME/.cache/claude-builds/split-tasks"
if [ ! -x "$program" ] || [ "$source" -nt "$program" ]; then
  mkdir -p "${program%/*}"
  swiftc -O -o "$program.$$" "$source" || exit 1
  mv -f "$program.$$" "$program"
fi
exec "$program" "$1"
