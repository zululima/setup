#!/usr/bin/env bash

# Security news for the software you maintain, from a list you tell Claude.
#
#   security-news.sh                what is on the list, how each version in it
#                                   is checked and every hole open in it
#   security-news.sh <YYYY-MM-DD>   what came out since that day, every Hacker
#                                   News security story included
#   security-news.sh --fetch        refresh the cache; security-news/install.sh
#                                   runs this every 15 minutes
#   security-news.sh --hook         UserPromptSubmit: hand a typed prompt what
#                                   this machine has not shown yet
#   security-news.sh --later <id>   put the items of a note away for an hour,
#                                   for a reply that asks something else
#
# The list is ~/.claude/security-news/watch.json, in the form the security-news
# skill shows. Versions come from the list and from the Dockerfiles and lock
# files of the checkouts it names. They are compared with the security pages of
# Node, PHP, Rust, nginx, Tailscale, MySQL and Amazon's Aurora MySQL, with the
# public CVE records of RustDesk and Syncthing, with the advisories of each
# GitHub repository the list names and, for packages, with a local copy of the
# OSV database. A name with no feed, such as redis, gets the
# Hacker News stories of 20 points or more with it and a security word in the
# title.
#
# --hook shows each finding once per machine, and a hole with no fixed version
# again once there is one. A note with a hole that a newer version closes has
# the reply end on the question whether Claude fixes it in a session of its
# own. Holes over 7 days old when an entry is first checked come as one line of
# counts. It starts a fetch in the background when the last one is over 30
# minutes old or older than the list.
#
# The work is done by the Rust program in security-news/, which the first three
# commands build first when its source has changed. Building it needs cargo.

set -uo pipefail

state=${SECURITY_NEWS_STATE:-$HOME/.local/state/claude-security-news}
list=${SECURITY_NEWS_LIST:-$HOME/.claude/security-news/watch.json}
src=$(dirname "$0")/../security-news
program=$state/security-news
# Homebrew's rustup puts cargo on no PATH.
export PATH="$PATH:/opt/homebrew/opt/rustup/bin:/usr/local/opt/rustup/bin:$HOME/.cargo/bin"

version() { cat "$src"/Cargo.* "$src"/src/*.rs | cksum; }

# A failed build leaves the last program in place and its reason in build.log.
build() {
  local version
  version=$(version)
  [ -x "$program" ] && [ "$version" = "$(cat "$state/built" 2>/dev/null)" ] && return
  mkdir -p "$state" 2>/dev/null
  find "$state/build" -maxdepth 0 -mmin +30 -exec rm -rf {} + 2>/dev/null
  mkdir "$state/build" 2>/dev/null || return
  [ -t 2 ] && echo 'Building the program, which takes about half a minute.' >&2
  if cargo build --release --locked --manifest-path "$src/Cargo.toml" --target-dir "$state/build" >"$state/build.log" 2>&1; then
    mv "$state/build/release/security-news" "$program" && printf '%s\n' "$version" >"$state/built"
    rm -f "$state/build.log"
  else
    cat "$state/build.log" >&2
  fi
  rm -rf "$state/build"
}

tell() {
  jq -n --arg text "$1" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $text}}'
  exit 0
}

# True for a key this machine has not seen, which it then has.
first() {
  ! grep -qxF -- "$1" "$state/seen" && printf '%s\n' "$1" >>"$state/seen"
}

hook() {
  local prompt text
  prompt=$(jq -r '.prompt // "" | gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "")
    | gsub("^\\s+|\\s+$"; "")' 2>/dev/null)
  case "$prompt" in
    '' | '<task-notification'* | '<cross-session-message'* | '<agent-message'* | '<teammate-message'* | \
      'Background (from the session that started this one)'* | 'Run these prompt files one after another'*) exit 0 ;;
  esac
  mkdir -p "$state" && touch "$state/seen" || exit 0
  if [ ! -f "$list" ]; then
    first no-list && tell 'security-news has no list of what the user maintains yet, so it checks nothing. After the answer, ask the user which services and apps they maintain and where each runs, then write the list as the security-news skill says.'
    exit 0
  fi
  if [ -z "$(find "$state/fetched" -mmin -30 2>/dev/null)" ] || [ "$list" -nt "$state/fetched" ]; then
    (trap '' HUP; exec bash "$0" --fetch) </dev/null >/dev/null 2>&1 &
  fi
  if [ -s "$state/build.log" ] && [ ! -d "$state/build" ] && first "build:$(version)"; then
    text='it checks nothing'
    [ -x "$program" ] && text='the last one that did still runs'
    tell "The source of security-news did not build, so $text. After the answer, say so and what is missing, from $state/build.log:
$(tail -n 5 "$state/build.log")"
  fi
  # Most prompts stop here: each line of keys holds those of one finding.
  [ -f "$state/keys" ] && awk -F'\t' 'FILENAME == ARGV[1] {s[$0] = 1; next}
    {new = 1; for (i = 1; i <= NF; i++) if ($i in s) new = 0; if (new) {found = 1; exit}}
    END {exit !found}' "$state/seen" "$state/keys" || exit 0
  text=$("$program" --show) && [ -n "$text" ] && tell "$text"
  exit 0
}

case "${1:-}" in
  --hook) hook ;;
  '' | --fetch | [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9])
    build
    if [ ! -x "$program" ]; then
      [ -s "$state/build.log" ] || echo 'The program is being built, try again in a minute.' >&2
      exit 1
    fi
    exec "$program" "$@" ;;
  --later) exec "$program" "$@" ;;
  *) sed -n '3,16p' "$0" >&2; exit 2 ;;
esac
