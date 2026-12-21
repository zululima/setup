#!/usr/bin/env bash

# Claude Code PreToolUse hook for Bash. Refuses once a git push that puts a
# new entry at the top of a public repository of the gh user's own, other
# than a fork or one with a GitHub Pages site, unless GitHub renders or reads
# that entry there: a README, a licence, a contributing guide, a code of
# conduct, a security or support policy, CITATION.cff, .github, .gitmodules,
# or the src folder that holds the rest. The repository comes from git -C or
# the last cd before the push, else the working directory; the remote from
# the push's first argument that names one, else the branch's own, else
# origin; and new means missing from that remote's default branch as last
# fetched. gh is asked only when a push holds such an entry, and its answers
# are kept for a day. The same entries pushed again go through, for a file
# the user asked to keep at the top. It backs the rule in the pull-requests
# skill that the top of such a repository shows only what GitHub renders.

set -u

command -v jq >/dev/null 2>&1 || exit 0
command -v git >/dev/null 2>&1 || exit 0
input="$(cat)"
cmd="$(jq -r '.tool_input.command // empty' <<<"$input" 2>/dev/null)" || exit 0
case "$cmd" in
  *git*push*) ;;
  *) exit 0 ;;
esac
cwd="$(jq -r '.cwd // empty' <<<"$input" 2>/dev/null)"
[ -n "$cwd" ] || cwd="$PWD"
session="$(jq -r '.session_id // "none"' <<<"$input" 2>/dev/null)"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/claude-code/root-rendered-only"
allowed='^(readme(\..*)?|licen[cs]e(\..*|-.*)?|copying(\..*)?|contributing(\..*)?|code_of_conduct(\..*)?|security(\..*)?|support(\..*)?|citation\.cff|\.github|\.gitmodules|src)$'

expand() {
  local d="$1"
  d="${d#\"}"; d="${d%\"}"; d="${d#\'}"; d="${d%\'}"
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

# Reads the day-old cache file $1, or fills it with the output of the rest.
cached() {
  local file="$1"
  shift
  if [ -f "$file" ] && [ -z "$(find "$file" -mmin +1440 2>/dev/null)" ]; then
    cat "$file"
    return
  fi
  local out
  out="$("$@" 2>/dev/null)" || return 1
  mkdir -p "$(dirname "$file")" && printf '%s\n' "$out" > "$file"
  printf '%s\n' "$out"
}

check_push() {
  local repo="$1" args="$2" remote="" ref="" word branch base url slug info private fork pages owner login new name key
  repo="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null)" || return 0
  for word in $args; do
    case "$word" in
      -*) continue ;;
    esac
    if [ -z "$remote" ]; then
      remote="$word"
    elif [ -z "$ref" ]; then
      ref="${word#+}"
      ref="${ref%%:*}"
    fi
  done
  if [ -n "$remote" ] && ! git -C "$repo" remote get-url "$remote" >/dev/null 2>&1; then
    remote=""
  fi
  if [ -z "$remote" ]; then
    branch="$(git -C "$repo" symbolic-ref --short -q HEAD)"
    remote="$(git -C "$repo" config "branch.$branch.pushRemote" || git -C "$repo" config "branch.$branch.remote" || echo origin)"
  fi
  [ -n "$ref" ] && git -C "$repo" rev-parse -q --verify "$ref^{commit}" >/dev/null || ref=HEAD
  url="$(git -C "$repo" remote get-url "$remote" 2>/dev/null)" || return 0
  case "$url" in
    *github.com[:/]*) slug="${url#*github.com[:/]}"; slug="${slug%.git}"; slug="${slug%/}" ;;
    *) return 0 ;;
  esac
  case "$slug" in
    */*) ;;
    *) return 0 ;;
  esac
  base=""
  for name in "refs/remotes/$remote/HEAD" "refs/remotes/$remote/main" "refs/remotes/$remote/master"; do
    if git -C "$repo" rev-parse -q --verify "$name^{commit}" >/dev/null; then
      base="$name"
      break
    fi
  done
  new="$(comm -23 \
    <(git -C "$repo" ls-tree --name-only "$ref" 2>/dev/null | sort) \
    <({ [ -z "$base" ] || git -C "$repo" ls-tree --name-only "$base" 2>/dev/null; } | sort) |
    while IFS= read -r name; do
      lower="$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')"
      [[ $lower =~ $allowed ]] || printf '%s\n' "$name"
    done)"
  [ -n "$new" ] || return 0
  command -v gh >/dev/null 2>&1 || return 0
  login="$(cached "$cache/login" gh api user --jq .login)" || return 0
  info="$(cached "$cache/repos/${slug//\//_}" gh api "repos/$slug" --jq '[.private, .fork, .has_pages, .owner.login] | @tsv')" || return 0
  IFS=$'\t' read -r private fork pages owner <<<"$info"
  [ "$private" = false ] && [ "$fork" = false ] && [ "$pages" = false ] || return 0
  [ "$(printf '%s' "$owner" | tr '[:upper:]' '[:lower:]')" = "$(printf '%s' "$login" | tr '[:upper:]' '[:lower:]')" ] || return 0
  key="$(printf '%s\n%s\n%s' "$session" "$slug" "$new" | cksum | cut -d ' ' -f 1)"
  [ ! -f "$cache/seen/$key" ] || return 0
  mkdir -p "$cache/seen" && : > "$cache/seen/$key"
  find "$cache/seen" -type f -mtime +7 -delete 2>/dev/null
  {
    echo "This push puts at the top of $slug, a public repository of yours, what GitHub does not render there:"
    printf '%s\n' "$new" | sed 's/^/  /'
    echo "Move each into src/, fix every path and command that names it, run what the README says, then commit and push again."
    echo "The top holds only the README, the licences, the other files GitHub reads there, .github/ and src/, so the README shows right under the file list."
    echo "The same entries pushed again go through, for a file the user asked by name to keep at the top."
  } >&2
  exit 2
}

dir="$cwd"
# Each simple command on its own line: the command cut at ;, &, | and newlines outside quotes.
while IFS= read -r seg; do
  if [[ $seg =~ ^[[:space:]]*(\()?[[:space:]]*cd[[:space:]]+([^[:space:]]+) ]]; then
    dir="$(expand "${BASH_REMATCH[2]}")"
    continue
  fi
  if [[ $seg =~ (^|[[:space:]])git((([[:space:]]+-C[[:space:]]+[^[:space:]]+)|([[:space:]]+-c[[:space:]]+[^[:space:]]+))*)[[:space:]]+push([[:space:]]+(.*))?$ ]]; then
    opts="${BASH_REMATCH[2]}" args="${BASH_REMATCH[7]}" repo="$dir"
    if [[ $opts =~ -C[[:space:]]+([^[:space:]]+) ]]; then
      repo="$(expand "${BASH_REMATCH[1]}")"
    fi
    check_push "$repo" "$args"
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
