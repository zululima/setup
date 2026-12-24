#!/usr/bin/env bash

# Claude Code PreToolUse hook for Bash, on Linux. Refuses a cd or pushd outside
# a subshell that moves the shell away from the session's start directory. The
# Bash tool keeps a directory inside the session's working directories from one
# call to the next, so a later command runs where it was not meant to, and
# while the shell sits in a folder, the Linux sandbox puts empty placeholders
# for protected names, such as .claude/.cc-writes, into it and every folder
# between it and the start directory. They stay on disk, and in a folder that
# Syncthing shares they reach the other machines, which the refusal then names.
# The sandbox's temp folder, /tmp/claude-<uid>, goes through, since the tool
# puts the shell back after a cd into it, and so does any cd of a subagent,
# whose calls all start in its start directory. The shared folders come from
# Syncthing's config.xml, or are ~/.claude and ~/Misc when it names none. Each
# target is read as the shell reads a word, with ~, $HOME, $CLAUDE_PROJECT_DIR
# and a path relative to the directory before it resolved, and $TMPDIR as the
# sandbox sets it, so not in a call outside the sandbox or in one that sets it.
# A target with any other variable counts as leaving, cd - is let through, and
# heredoc bodies are not looked at. The parsing is a heuristic.

set -u

[ "${CD_SYNCED_OS:-$(uname)}" = Linux ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0
input="$(cat 2>/dev/null)"
[ -z "$(printf '%s' "$input" | jq -r '.agent_id // empty' 2>/dev/null)" ] || exit 0
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)" || exit 0
case "$cmd" in
  *cd[[:space:]\;\&\|]* | *cd | *pushd[[:space:]]*) ;;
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
    while (match(s, /(^|[;&|{])[ \t]*((then|do|else|time|command|builtin)[ \t]+)*(cd|pushd)([ \t;&|]|$)/)) {
      len = RLENGTH
      if (index(";&|", substr(s, RSTART + len - 1, 1))) len--
      rest = substr($0, base + RSTART + len)
      base += RSTART + len - 1
      s = substr(s, RSTART + len)
      while (match(rest, /^[ \t]*(-[LPqse@]+|--)[ \t]+/)) rest = substr(rest, RLENGTH + 1)
      sub(/^[ \t]+/, "", rest)
      print "=" word(rest)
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

start="${CLAUDE_PROJECT_DIR:-}"
[ -n "$start" ] && start="$(norm "$start")"
dir="$(norm "$cwd")"
temp="/tmp/claude-$(id -u)"
tmp="$temp"
case "$cmd" in *TMPDIR=*) tmp='$TMPDIR' ;; esac
printf '%s' "$input" | jq -e '.tool_input.dangerouslyDisableSandbox == true' >/dev/null 2>&1 && tmp='$TMPDIR'
hit=""
left=""
while IFS= read -r t; do
  t="${t#=}"
  d="${t//\$\{HOME\}/$HOME}"
  d="${d//\$HOME/$HOME}"
  d="${d//\$\{CLAUDE_PROJECT_DIR\}/$start}"
  d="${d//\$CLAUDE_PROJECT_DIR/$start}"
  d="${d//\$\{TMPDIR\}/$tmp}"
  d="${d//\$TMPDIR/$tmp}"
  case "$d" in
    -) dir=""; continue ;;
    *'$'* | *'`'* | *'*'* | *'?'*) dir=""; hit="$t"; left=1; break ;;
    '' | "~") d="$HOME" ;;
    "~/"*) d="$HOME/${d#\~/}" ;;
    /*) ;;
    *) [ -n "$dir" ] || { hit="$t"; left=1; break; }; d="$dir/$d" ;;
  esac
  prev="$dir"
  dir="$(norm "$d")"
  case "$dir/" in "$temp"/*) continue ;; esac
  [ "$dir" = "$start" ] || [ "$dir" = "$prev" ] || { hit="$t"; left=1; break; }
done <<EOF
$targets
EOF
[ -n "$left" ] || exit 0

roots=""
for conf in "$HOME/.local/state/syncthing/config.xml" "$HOME/.config/syncthing/config.xml"; do
  [ -f "$conf" ] || continue
  roots="$(grep -o '<folder [^>]*' "$conf" 2>/dev/null | sed -n 's/.* path="\([^"]*\)".*/\1/p')"
  break
done
[ -n "$roots" ] || roots="$HOME/.claude
$HOME/Misc"

shared=""
if [ -n "$dir" ]; then
  real="$(norm "$dir" real)"
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    case "$r" in "~") r="$HOME" ;; "~/"*) r="$HOME/${r#\~/}" ;; esac
    for root in "$(norm "$r")" "$(norm "$r" real)"; do
      [ "$root" != / ] || continue
      case "$dir/" in "$root"/*) shared="$root"; break 2 ;; esac
      case "$real/" in "$root"/*) shared="$root"; break 2 ;; esac
    done
  done <<EOF
$roots
EOF
fi
[ -n "$shared" ] || [ -n "$start" ] || exit 0

if [ -n "$shared" ]; then
  cat >&2 <<EOF
Refused: cd${hit:+ $hit} moves the shell into $shared, a folder that Syncthing
shares, and the Bash tool can keep that directory for the calls after this
one. While the shell sits there, the sandbox leaves empty placeholder folders
such as .claude/.cc-writes in it and in the folders above it, and Syncthing
carries them to the other machine.
EOF
else
  cat >&2 <<EOF
Refused: cd${hit:+ $hit} moves the shell away from $start,
the directory this session started in, and the Bash tool can keep the new
directory for the calls after this one, so a later command runs where it was
not meant to, such as in another session's checkout, and the sandbox leaves
empty placeholder folders such as .claude/.cc-writes there.
EOF
fi
cat >&2 <<EOF
Name the full path in the command, use the tool's own directory flag, such
as git -C or npm --prefix, or run the steps in a subshell, which keeps the
directory it started in:

  (cd <dir> || exit 1; first; second)

A cd back to the start directory goes through.
EOF
exit 2
