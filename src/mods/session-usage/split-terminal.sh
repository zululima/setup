#!/usr/bin/env bash

# Puts the Terminal pane of the session with the given title under its other side panes, for the
# usage mod. Mac only. Builds split-terminal.swift on its first run and after each change to it, with
# swiftc from Xcode or its command line tools, and leaves with the program's exit code, 4 for not now.

set -eu

[ "$(uname)" = Darwin ] || exit 1
source="$(cd "$(dirname "$0")" && pwd)/split-terminal.swift"
program="$HOME/.cache/claude-builds/split-terminal"
if [ ! -x "$program" ] || [ "$source" -nt "$program" ]; then
  mkdir -p "${program%/*}"
  swiftc -O -o "$program.$$" "$source" || exit 1
  mv -f "$program.$$" "$program"
fi
exec "$program" "$1"
