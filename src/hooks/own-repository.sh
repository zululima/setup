#!/usr/bin/env bash

# Claude Code PreToolUse hook for Bash, Write, Edit and MultiEdit. Refuses once a git add, a git
# commit or a file write that puts a new part into a repository of several tools, so the session
# first asks itself whether the part belongs in a repository of its own, as one made for a single
# game does. Such a repository is one whose origin belongs to an account gh is signed in to, with
# no upstream remote, where at least three folders right under src/, or at the top, hold a README.md
# or an installing.md of their own in the last commit. A part is a folder beside those that the last
# commit lacks, other than one such as docs or assets. The repository comes from git -C or the last
# cd before the git command, else the working directory. The same part goes through the second time
# in a session. It backs the rule in repository.md of the pull-requests skill that a part made for
# one game goes into that game's own repository.

set -u
command -v jq >/dev/null 2>&1 || exit 0
command -v git >/dev/null 2>&1 || exit 0

tool="" cwd="" session="" file="" cmd=""
{
  IFS= read -r tool
  IFS= read -r cwd
  IFS= read -r session
  IFS= read -r file
  IFS= read -r -d '' cmd
} < <(jq -r '.tool_name // "", .cwd // "", .session_id // "none", .tool_input.file_path // "",
  .tool_input.command // ""' 2>/dev/null)
[ -n "$cwd" ] || cwd="$PWD"
# A command split over lines reads as one.
cmd="${cmd//\\$'\n'/ }"
seen="${XDG_CACHE_HOME:-$HOME/.cache}/claude-code/own-repository"
shared='^(docs?|assets|images|screenshots|tests?|scripts|examples|lib|common|shared|tools|\..*)$'
dir="$cwd"

expand() {
  local d="$1"
  d="${d#[\"\']}"; d="${d%[\"\']}"
  case "$d" in
    '~') d="$HOME" ;;
    '~/'*) d="$HOME/${d#'~/'}" ;;
    '$HOME'*) d="$HOME${d#'$HOME'}" ;;
    '${HOME}'*) d="$HOME${d#'${HOME}'}" ;;
  esac
  case "$d" in
    /*) printf '%s' "$d" ;;
    *) printf '%s/%s' "$dir" "$d" ;;
  esac
}

logins() {
  awk '/^[^ ]/ { gh = ($0 == "github.com:") } gh && /^    [^ ]/ { users = ($0 ~ /^    users:/) }
    gh && users && /^        [^ ]+:/ { sub(/^ +/, ""); sub(/:.*/, ""); print }
    gh && /^    user: / { print $2 }' "${GH_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/gh}/hosts.yml" 2>/dev/null
}

# The folder that holds the parts of repository $1, as "src/" or "", or nothing and a failure when
# the repository is no such collection of the user's own.
parts_root() {
  local url slug paged root
  url="$(git -C "$1" remote get-url origin 2>/dev/null)" || return 1
  case "$url" in
    *github.com[:/]*/*) slug="${url#*github.com[:/]}" ;;
    *) return 1 ;;
  esac
  logins | grep -qixF "${slug%%/*}" || return 1
  ! git -C "$1" remote get-url upstream >/dev/null 2>&1 || return 1
  paged="$(git -C "$1" ls-tree -r --name-only HEAD 2>/dev/null |
    grep -iE '^(src/)?[^/]+/(readme|installing)\.md$' | sed 's#/[^/]*$##' | sort -u)"
  for root in src/ ""; do
    if [ "$(printf '%s\n' "$paged" | grep -cE "^${root}[^/]+\$")" -ge 3 ]; then
      printf '%s' "$root"
      return 0
    fi
  done
  return 1
}

# Refuses once when one of the paths on stdin, each from the top of repository $1, lies in a part
# the last commit lacks.
check_paths() {
  local top="$1" root slug name part new="" key
  root="$(parts_root "$top")" || return 0
  while IFS= read -r name; do
    case "$name" in
      "$root"*/*) part="${name#"$root"}"; part="${part%%/*}" ;;
      *) continue ;;
    esac
    printf '%s' "$part" | grep -qiE "$shared" && continue
    git -C "$top" cat-file -e "HEAD:$root$part" 2>/dev/null && continue
    key="$(printf '%s\n%s\n%s' "$session" "$top" "$part" | cksum | cut -d ' ' -f 1)"
    [ ! -f "$seen/$key" ] || continue
    mkdir -p "$seen" && : > "$seen/$key"
    new="$new$root$part
"
  done
  [ -n "$new" ] || return 0
  find "$seen" -type f -mtime +7 -delete 2>/dev/null
  slug="$(git -C "$top" remote get-url origin | sed -E 's#.*github\.com[:/]##; s#\.git$##')"
  {
    echo "This adds a new part to $slug, a repository of several tools of the user's own:"
    printf '%s' "$new" | sort -u | sed 's/^/  /'
    echo "Settle first whether it belongs there:"
    echo "- Made for one game, or for a client or launcher of that game, such as a mod, a tool, a fix or a setting: it goes into that game's own repository, never here. gh repo list shows whether the game has one. When it has none, leave the part uncommitted outside this repository, and end the turn with the question whether to create one, named like the user's others, such as gta-iv-ps3-purist, with yes as the recommended answer."
    echo "- Made for anything else that this repository's README and description do not cover: ask the same about a repository of its own."
    echo "- Covered by them and made for no single game, or put here by the user's own words: the same call again goes through."
    echo "The rule is in ~/.claude/skills/pull-requests/repository.md."
  } >&2
  exit 2
}

case "$tool" in
  Write | Edit | MultiEdit)
    [ -n "$file" ] || exit 0
    file="$(expand "$file")"
    near="$(dirname "$file")"
    while [ ! -d "$near" ] && [ "$near" != / ]; do near="$(dirname "$near")"; done
    near="$(cd "$near" 2>/dev/null && pwd -P)" || exit 0
    top="$(git -C "$near" rev-parse --show-toplevel 2>/dev/null)" || exit 0
    prefix="$(git -C "$near" rev-parse --show-prefix 2>/dev/null)"
    # The part of the path after the nearest folder that exists.
    depth="$(dirname "$file")" tail="$(basename "$file")"
    while [ ! -d "$depth" ] && [ "$depth" != / ]; do
      tail="$(basename "$depth")/$tail"
      depth="$(dirname "$depth")"
    done
    check_paths "$top" <<<"$prefix$tail"
    exit 0
    ;;
  Bash) ;;
  *) exit 0 ;;
esac
case "$cmd" in
  *git*add* | *git*commit*) ;;
  *) exit 0 ;;
esac

# The paths a git add or commit run in folder $1 with the arguments $3 puts into the repository.
added_paths() {
  local at="$1" verb="$2" args="$3" top prefix word whole=""
  top="$(git -C "$at" rev-parse --show-toplevel)"
  prefix="$(git -C "$at" rev-parse --show-prefix)"
  if [ "$verb" = commit ]; then
    git -C "$top" diff --cached --name-only --diff-filter=AR HEAD
    return
  fi
  set -f
  for word in $args; do
    word="${word%)}"; word="${word#[\"\']}"; word="${word%[\"\']}"
    case "$word" in
      -A | --all | . | ./ | :/) whole=1; continue ;;
      -*) continue ;;
      "$top"/*) word="${word#"$top"/}" ;;
      '~/'* | '$HOME/'* | /*) word="$(expand "$word")"; word="${word#"$top"/}" ;;
      *) word="$prefix${word#./}" ;;
    esac
    word="${word%/}"
    [ "$word" != src ] || { whole=1; continue; }
    # A file right beside the parts is none, also one the command is about to make.
    if [ -d "$top/$word" ] || { [ ! -e "$top/$word" ] && [[ ${word##*/} != *.* ]]; }; then
      word="$word/"
    fi
    printf '%s\n' "$word"
  done
  set +f
  [ -z "$whole" ] || git -C "$top" ls-files --others --exclude-standard
}

# Each simple command on its own line: the command cut at ;, &, | and newlines outside quotes.
while IFS= read -r seg; do
  if [[ $seg =~ ^[[:space:]]*(\()?[[:space:]]*cd[[:space:]]+([^[:space:]\)]+) ]]; then
    dir="$(expand "${BASH_REMATCH[2]}")"
    continue
  fi
  if [[ $seg =~ (^|[[:space:]\(])git((([[:space:]]+-C[[:space:]]+[^[:space:]]+)|([[:space:]]+-c[[:space:]]+[^[:space:]]+))*)[[:space:]]+(add|commit)([[:space:]]+(.*))?$ ]]; then
    opts="${BASH_REMATCH[2]}" verb="${BASH_REMATCH[6]}" args="${BASH_REMATCH[8]}" repo="$dir"
    if [[ $opts =~ -C[[:space:]]+([^[:space:]]+) ]]; then
      repo="$(expand "${BASH_REMATCH[1]}")"
    fi
    top="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null)" || continue
    check_paths "$top" < <(added_paths "$repo" "$verb" "$args" 2>/dev/null)
  fi
done < <(printf '%s\n' "$cmd" | awk -v sq="'" '
  {
    n = length($0)
    for (i = 1; i <= n; i++) {
      c = substr($0, i, 1)
      if (q == sq) { seg = seg c; if (c == sq) q = ""; continue }
      if (q == "\"") { seg = seg c; if (c == "\"") q = ""; continue }
      if (c == sq || c == "\"") { q = c; seg = seg c; continue }
      if (c == ";" || c == "&" || c == "|") { print seg; seg = ""; continue }
      seg = seg c
    }
    if (q == "") { print seg; seg = "" }
  }
  END { if (seg != "") print seg }')
exit 0
