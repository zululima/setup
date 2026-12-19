#!/usr/bin/env bash

# Claude Code PreToolUse hook for Bash, on Linux. Refuses a cd or pushd outside
# a subshell into a folder that Syncthing shares, unless it goes back to the
# session's start directory. The Bash tool keeps the shell's directory from one
# call to the next, and while the shell sits in a folder, the Linux sandbox puts
# empty placeholders for protected names, such as .claude/.cc-writes, into it
# and every folder between it and the start directory. They stay on disk, and
# Syncthing carries them to the other machines. The shared folders come from
# Syncthing's config.xml, or are ~/.claude and ~/Misc when it names none. Each
# target is read as the shell reads a word, with ~, $HOME and a path relative
# to the directory before it resolved; a target with any other variable, and
# heredoc bodies, are not looked at. The parsing is a heuristic.

set -u

[ "${CD_SYNCED_OS:-$(uname)}" = Linux ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0
input="$(cat 2>/dev/null)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)" || exit 0
case "$cmd" in
  *cd[[:space:]]* | *pushd[[:space:]]*) ;;
  *) exit 0 ;;
esac
cwd="$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)"
cwd="${cwd:-$PWD}"
cmd="${cmd%%<<*}"
cmd="${cmd//\\$'\n'/ }"

targets="$(printf '%s' "$cmd" | awk '
  function word(w,   r, i, c, q, n) {
    r = ""; q = ""; n = length(w)
    for (i = 1; i <= n; i++) {
      c = substr(w, i, 1)
      if (q == "\047") { if (c == q) q = ""; else r = r c; continue }
      if (q == "\"") {
        if (c == q) q = ""
        else if (c == "\\" && index("\"\\$`", substr(w, i + 1, 1))) r = r substr(w, ++i, 1)
        else r = r c
        continue
      }
      if (c == "\\") { r = r substr(w, ++i, 1); continue }
      if (c == "\047" || c == "\"") { q = c; continue }
      if (index(" \t\n;&|()<>", c)) break
      r = r c
    }
    return r
  }
  BEGIN { RS = "\001" }
  {
    s = ""; q = ""; depth = 0; n = length($0)
    for (i = 1; i <= n; i++) {
      c = substr($0, i, 1)
      if (q != "\047" && c == "\\") { s = s "__"; i++; continue }
      if (q == "" && (c == "\047" || c == "\"" || c == "`")) { q = c; s = s "_"; continue }
      if (q != "") { if (c == q) q = ""; s = s "_"; continue }
      if (c == "(" && substr($0, i + 1, 1) == ")") { s = s "__"; i++; continue }
      if (c == "(") { depth++; s = s "_"; continue }
      if (c == ")") { if (depth > 0) depth--; s = s "_"; continue }
      if (c == "\n") c = ";"
      s = s (depth > 0 ? "_" : c)
    }
    base = 0
    while (match(s, /(^|[;&|{])[ \t]*((then|do|else|time|command|builtin)[ \t]+)*(cd|pushd)([ \t]|$)/)) {
      rest = substr($0, base + RSTART + RLENGTH)
      base += RSTART + RLENGTH - 1
      s = substr(s, RSTART + RLENGTH)
      while (match(rest, /^[ \t]*-[LPqse@]+[ \t]+/)) rest = substr(rest, RLENGTH + 1)
      sub(/^[ \t]+/, "", rest)
      print word(rest)
    }
  }')"
[ -n "$targets" ] || exit 0

# A path with . and .. taken out, as the shell reads it, or with its links
# resolved too when the second argument is set and the folder exists.
norm() {
  local p="$1" out="" seg
  [ -n "${2:-}" ] && [ -d "$p" ] && p="$(cd -- "$p" 2>/dev/null && pwd -P)"
  local IFS=/
  set -f
  for seg in $p; do
    case "$seg" in
      '' | .) ;;
      ..) out="${out%/*}" ;;
      *) out="$out/$seg" ;;
    esac
  done
  set +f
  printf '%s\n' "${out:-/}"
}

roots=""
for conf in "$HOME/.local/state/syncthing/config.xml" "$HOME/.config/syncthing/config.xml"; do
  [ -f "$conf" ] || continue
  roots="$(grep -o '<folder [^>]*' "$conf" 2>/dev/null | sed -n 's/.* path="\([^"]*\)".*/\1/p')"
  break
done
[ -n "$roots" ] || roots="$HOME/.claude
$HOME/Misc"

start="${CLAUDE_PROJECT_DIR:-}"
[ -n "$start" ] && start="$(norm "$start")"
dir="$cwd"
hit=""
while IFS= read -r t; do
  d="${t//\$\{HOME\}/$HOME}"
  d="${d//\$HOME/$HOME}"
  case "$d" in
    - | *'$'* | *'`'* | *'*'* | *'?'*) dir=""; continue ;;
    '' | "~") d="$HOME" ;;
    "~/"*) d="$HOME/${d#\~/}" ;;
    /*) ;;
    *) [ -n "$dir" ] || continue; d="$dir/$d" ;;
  esac
  dir="$(norm "$d")"
  [ "$dir" != "$start" ] || continue
  real="$(norm "$dir" real)"
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    case "$r" in "~") r="$HOME" ;; "~/"*) r="$HOME/${r#\~/}" ;; esac
    for root in "$(norm "$r")" "$(norm "$r" real)"; do
      [ "$root" != / ] || continue
      case "$dir/" in "$root"/*) hit="$t"; break 3 ;; esac
      case "$real/" in "$root"/*) hit="$t"; break 3 ;; esac
    done
  done <<EOF
$roots
EOF
done <<EOF
$targets
EOF
[ -n "$hit" ] || exit 0

cat >&2 <<EOF
Refused: cd $hit moves the shell into $root, a folder that Syncthing
shares, and the Bash tool can keep that directory for the calls after this
one. While the shell sits there, the sandbox leaves empty placeholder folders
such as .claude/.cc-writes in it and in the folders above it, and Syncthing
carries them to the other machine. Name the full path in the command, use
the tool's own directory flag, such as git -C, or run the steps in a
subshell, which keeps the directory it started in:

  (cd <dir> || exit 1; first; second)
EOF
exit 2
