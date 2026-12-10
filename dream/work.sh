#!/usr/bin/env bash
# Prints what a dream run on this host leaves out because its Claude Code account may not read
# work. work-hosts.txt beside this script lists the hosts that may; with no such file every host
# may, and this prints nothing.
#   work.sh owners       the owners whose repositories are work: the owners= line of
#                        ~/.claude/shared-memories.conf
#   work.sh held FILE... each given transcript that a host which may read work should read
#                        instead: one whose session ran outside this host's home, as on another
#                        machine, or in a checkout here whose origin belongs to a work owner
#   work.sh dirs         the folders of ~/.claude/projects whose memory is work: one whose
#                        sessions ran in such a checkout, or whose name places it in a Projects
#                        folder named like a work owner's repository; every folder made outside
#                        this host's home when that list of repositories cannot be read
set -u
hosts=~/.claude/dream/work-hosts.txt
[ -f "$hosts" ] || exit 0
grep -qxF "$(uname -n | cut -d. -f1)" "$hosts" && exit 0
owners=$(sed -n 's/^owners=//p' ~/.claude/shared-memories.conf 2>/dev/null | tr ', ' '\n\n' | grep .)
[ -n "$owners" ] || exit 0

first_cwd() { grep -m1 -oh '"cwd":"[^"]*"' "$@" 2>/dev/null | head -n 1 | cut -d'"' -f4; }
work_checkout() {
  local url owner
  url=$(git -C "$1" remote get-url origin 2>/dev/null) || return 1
  owner=$(printf '%s\n' "$url" | sed -E 's#^(https?://[^/]+/|[^@]+@[^:]+:)##; s#/.*##')
  printf '%s\n' "$owners" | grep -qixF "$owner"
}

case "${1:-}" in
  owners)
    printf '%s\n' "$owners"
    ;;
  held)
    shift
    for f in "$@"; do
      cwd=$(first_cwd "$f")
      case "$cwd" in
        "$HOME" | "$HOME"/*) [ -d "$cwd" ] && work_checkout "$cwd" && echo "$f" ;;
        *) echo "$f" ;;
      esac
    done
    ;;
  dirs)
    names=$(for o in $owners; do gh repo list "$o" --limit 1000 --json name --jq '.[].name' || exit 1; done 2>/dev/null) || names=''
    names=$(printf '%s\n' "$names" | tr '[:upper:]' '[:lower:]' | grep .)
    here=$(printf '%s' "$HOME" | tr '/.' '--')
    for path in ~/.claude/projects/*/; do
      d=$(basename "$path")
      cwd=$(first_cwd "$path"*.jsonl)
      if [ -n "$cwd" ] && [ -d "$cwd" ] && work_checkout "$cwd"; then
        echo "$d"
        continue
      fi
      lower=$(printf '%s' "$d" | tr '[:upper:]' '[:lower:]')
      if [ -z "$names" ]; then
        case "$d" in "$here" | "$here"-*) ;; *) echo "$d" ;; esac
        continue
      fi
      rest=${lower#*-projects-}
      [ "$rest" = "$lower" ] && continue
      while IFS= read -r n; do
        case "$rest" in "$n" | "$n"-*) echo "$d"; break ;; esac
      done <<< "$names"
    done
    ;;
  *)
    echo "usage: work.sh owners | held FILE... | dirs" >&2
    exit 2
    ;;
esac
