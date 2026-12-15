#!/usr/bin/env bash
# Lets a dream run on one host audit the checkouts of another host that shares ~/.claude.
#   projects.sh [write]           lists the git checkouts under ~/Projects and ~/src, with their
#                                 remotes, in ~/.claude/dream/projects/<host>.jsonl
#   projects.sh resolve [PATH...] for each path, given or one per line on stdin, prints four
#                                 tab-separated fields: the path, the main checkout to read, the
#                                 checkout it stands for and the host that holds that one, with ~
#                                 for the home folder. A path in a checkout here maps to that
#                                 checkout. One in another host's list, a ~ path read against
#                                 that host's home, maps to a checkout here with the same origin,
#                                 or else to a partial clone of the origin's default branch under
#                                 ~/.cache/claude-builds/dream/, made or brought up to date by the
#                                 call. A path it cannot place is named on stderr.
# Runs on macOS's bash 3.2 and BSD tools as well as on Linux.
set -u
lists=~/.claude/dream/projects
cache=~/.cache/claude-builds/dream
host=$(uname -n | cut -d. -f1)
tab=$(printf '\t')
export GIT_TERMINAL_PROMPT=0 GIT_LFS_SKIP_SMUDGE=1 GIT_ALLOW_PROTOCOL=https:ssh
export GIT_SSH_COMMAND='ssh -o BatchMode=yes'

tilde() { case $1 in "$HOME") echo '~' ;; "$HOME"/*) echo "~/${1#"$HOME"/}" ;; *) echo "$1" ;; esac; }

# The same repository gives the same key over https and ssh: github.com/owner/repo.
key() {
  printf '%s\n' "$1" | sed -E 's#^[a-z+]+://##; s#^[^@/]+@##; s#^([^/:]+):([^0-9])#\1/\2#; s#\.git/*$##; s#/+$##' |
    tr '[:upper:]' '[:lower:]'
}
fetch_url() { case $(key "$1") in github.com/*/*) echo "https://$(key "$1").git" ;; *) echo "$1" ;; esac; }

main_of() {
  local c
  c=$(git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || return 1
  case $c in */.git) dirname "$c" ;; *) git -C "$1" rev-parse --show-toplevel 2>/dev/null ;; esac
}

write() {
  local out g p wt
  out=$(for root in ~/Projects ~/src; do
    [ -d "$root" ] && find "$root" -maxdepth 3 -name node_modules -prune -o -type d -name .git -print -prune
  done | LC_ALL=C sort | while IFS= read -r g; do
    p=${g%/.git}
    git -C "$p" config --get-regexp '^remote\..*\.url$' |
      sed -E "s#^remote\\.(.*)\\.url #\\1$tab#; s#://[^/@]+@#://#" |
      jq -cRn --arg path "$p" --arg home "$HOME" \
        '{path: $path, main: $path, home: $home, remotes: ([inputs | split("\t") | {(.[0]): .[1]}] | add // {})}'
    git -C "$p" worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p' | while IFS= read -r wt; do
      case $wt in ("$p" | "$p"/*) ;; (*) jq -cn --arg path "$wt" --arg main "$p" --arg home "$HOME" '{path: $path, main: $main, home: $home}' ;; esac
    done
  done)
  mkdir -p "$lists"
  [ "$out" = "$(cat "$lists/$host.jsonl" 2>/dev/null)" ] || printf '%s\n' "$out" | grep . > "$lists/$host.jsonl"
  echo "$(printf '%s\n' "$out" | grep -c '"remotes"') checkouts in $(tilde "$lists/$host.jsonl")"
}

place() {
  local in=$1 p m best len h main home rel theirs origin k mine c b name url others
  p=$in
  case $p in '~') p=$HOME ;; '~/'*) p=$HOME/${p#'~/'} ;; esac
  if [ -e "$p" ] && m=$(main_of "$p"); then
    printf '%s\t%s\t%s\t%s\n' "$in" "$(tilde "$m")" "$(tilde "$m")" "$host"
    return 0
  fi
  best=$(for f in "$lists"/*.jsonl; do
    [ -f "$f" ] && [ "$f" != "$lists/$host.jsonl" ] || continue
    h=${f##*/}
    jq -r --arg p "$p" --arg here "$HOME" --arg h "${h%.jsonl}" '
      (if $p == $here or ($p | startswith($here + "/")) then .home + ($p | ltrimstr($here)) else $p end) as $c
      | .path as $e | select($c == $e or ($c | startswith($e + "/")))
      | [(.path | length), $h, .main, .home] | @tsv' "$f"
  done | sort -t "$tab" -k1,1nr | head -n 1)
  [ -n "$best" ] || { echo "projects.sh: $in: in no checkout here or in another host's list" >&2; return 1; }
  IFS=$tab read -r len h main home <<< "$best"
  rel=$main
  case $main in "$home"/*) rel=${main#"$home"/} ;; esac
  case $rel in /*) theirs=$rel ;; *) theirs="~/$rel" ;; esac
  origin=$(jq -r --arg m "$main" 'select(.path == $m) | .remotes.origin // empty' "$lists/$h.jsonl")
  [ -n "$origin" ] || { echo "projects.sh: $in: $theirs on $h has no origin remote" >&2; return 1; }
  k=$(key "$origin")

  mine=$({
    case $rel in (/*) ;; (*) echo "$HOME/$rel" ;; esac
    [ -f "$lists/$host.jsonl" ] && jq -r 'select(.remotes.origin) | .path' "$lists/$host.jsonl"
  } | while IFS= read -r c; do
    [ -d "$c" ] && [ "$(key "$(git -C "$c" remote get-url origin 2>/dev/null)")" = "$k" ] && { echo "$c"; break; }
  done)
  if [ -n "$mine" ]; then
    printf '%s\t%s\t%s\t%s\n' "$in" "$(tilde "$mine")" "$(tilde "$mine")" "$host"
    return 0
  fi

  c=$cache/$k
  if [ ! -d "$c/.git" ]; then
    mkdir -p "${c%/*}" && git clone -q --filter=blob:none "$(fetch_url "$origin")" "$c" ||
      { echo "projects.sh: $in: could not clone $origin" >&2; return 1; }
  fi
  jq -r --arg m "$main" 'select(.path == $m) | .remotes | to_entries[] | select(.key != "origin") | "\(.key)\t\(.value)"' \
    "$lists/$h.jsonl" | while IFS=$tab read -r name url; do
    git -C "$c" remote get-url "$name" > /dev/null 2>&1 && continue
    git -C "$c" remote add "$name" "$(fetch_url "$url")" &&
      git -C "$c" config "remote.$name.promisor" true &&
      git -C "$c" config "remote.$name.partialclonefilter" blob:none
  done
  if [ -z "$(find "$c/.git/FETCH_HEAD" -mmin -30 2>/dev/null)" ]; then
    git -C "$c" fetch -q --prune origin || { echo "projects.sh: $in: could not fetch $origin" >&2; return 1; }
    others=$(git -C "$c" remote | grep -vx origin)
    [ -z "$others" ] || git -C "$c" fetch -q --prune --multiple $others 2> /dev/null ||
      echo "projects.sh: $in: could not fetch every remote of $(tilde "$c")" >&2
  fi
  git -C "$c" remote set-head origin --auto > /dev/null 2>&1
  b=$(git -C "$c" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null) &&
    git -C "$c" switch -q --discard-changes -C "${b#origin/}" "$b" ||
    { echo "projects.sh: $in: could not check out the default branch in $(tilde "$c")" >&2; return 1; }
  printf '%s\t%s\t%s\t%s\n' "$in" "$(tilde "$c")" "$theirs" "$h"
}

resolve() {
  local a
  if [ $# -gt 0 ]; then
    for a; do place "$a" < /dev/null; done
  else
    while IFS= read -r a; do [ -z "$a" ] || place "$a" < /dev/null; done
  fi
  return 0
}

case "${1:-}" in
  "" | write) write ;;
  resolve) shift && resolve "$@" ;;
  *) echo "usage: projects.sh [write] | resolve [PATH...]" >&2 && exit 2 ;;
esac
