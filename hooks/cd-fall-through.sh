#!/usr/bin/env bash

# Claude Code PreToolUse hook for Bash. Refuses a command in which a part after
# a ; or a line break still runs when a cd before it fails, inside a subshell
# too. That part then runs in the start directory, which in a shared checkout
# holds another session's branch. A cd guarded with || exit or || return, a
# plain cd after set -e, and a cd into a directory that exists already go
# through. The cd target and plain assignments are read as the shell reads a
# word, backslashes and quotes included, assignments are resolved in the
# target, and heredoc bodies are not looked at. The parsing is a heuristic.

set -u

command -v jq >/dev/null 2>&1 || exit 0
input="$(cat 2>/dev/null)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)" || exit 0
case "$cmd" in
  *cd[[:space:]]*) ;;
  *) exit 0 ;;
esac
cwd="$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)"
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
      if (c == " " || c == "\t") break
      r = r c
    }
    return r
  }
  BEGIN { RS = "\001" }
  {
    s = ""; o = ""; q = ""; n = length($0)
    for (i = 1; i <= n; i++) {
      c = substr($0, i, 1)
      if (q != "\047" && c == "\\") { s = s "__"; o = o c substr($0, ++i, 1); continue }
      o = o c
      if (q == "" && (c == "\047" || c == "\"")) q = c
      else if (q != "" && c == q) q = ""
      else if (q != "" && index(";&|()\n", c)) c = "_"
      s = s c
    }
    gsub(/[<>]&|&>/, "__", s)
    gsub(/\(\)/, "__", s)
    ns = ""; no = ""
    while (match(s, /(&&|\|\||\|)[ \t]*\n/)) {
      e = RSTART + RLENGTH - 1
      ns = ns substr(s, 1, e - 1) " "; no = no substr(o, 1, e - 1) " "
      s = substr(s, e + 1); o = substr(o, e + 1)
    }
    s = ns s; o = no o
    gsub(/\n/, ";", s)
    t = s; base = 0
    while (match(t, /(^|[;&|(])[ \t]*(export[ \t]+)?[A-Za-z_][A-Za-z0-9_]*=("[^"`]*"|\047[^\047]*\047|[^ \t;&|()"`\047]+)/)) {
      a = substr(t, RSTART, RLENGTH)
      v = substr(o, base + RSTART, RLENGTH)
      base += RSTART + RLENGTH - 1
      t = substr(t, RSTART + RLENGTH)
      whole = t == "" || t ~ /^[ \t;&|)]/
      match(a, /^[;&|(]?[ \t]*(export[ \t]+)?/)
      a = substr(a, RLENGTH + 1); v = substr(v, RLENGTH + 1)
      k = index(a, "=")
      name = substr(a, 1, k - 1)
      vars[name] = whole ? word(substr(v, k + 1)) : "$" name
    }
    before = ""; base = 0
    while (match(s, /(^|[;&|(])[ \t]*((then|do|else|\{)[ \t]+)?cd[ \t]+[^;&|)]*/)) {
      target = substr(s, RSTART, RLENGTH)
      raw = substr(o, base + RSTART, RLENGTH)
      base += RSTART + RLENGTH - 1
      before = before substr(s, 1, RSTART - 1)
      s = substr(s, RSTART + RLENGTH)
      r = s
      guarded = 0
      while (match(r, /^(&&|\|\||\|)[^;&|)]*/)) {
        if (substr(r, 1, RLENGTH) ~ /^\|\|[ \t]*(exit|return)/) { guarded = 1; break }
        r = substr(r, RLENGTH + 1)
      }
      if (r == s && before ~ /set[ \t]+-[a-z]*e|errexit/) guarded = 1
      if (guarded || r !~ /^;[ \t;]*[^ \t;)]/) continue
      if (r ~ /^;[ \t;]*(done|fi|esac|then|else|elif|do|\})([ \t;)]|$)/) continue
      match(target, /^[;&|(]?[ \t]*((then|do|else|\{)[ \t]+)?cd[ \t]+(-[LPe@]+[ \t]+)*/)
      target = word(substr(raw, RLENGTH + 1))
      for (name in vars) {
        if (index(vars[name], "$" name)) continue
        gsub("\\$\\{" name "\\}", vars[name], target)
        while (match(target, "\\$" name "([^A-Za-z0-9_]|$)"))
          target = substr(target, 1, RSTART - 1) vars[name] substr(target, RSTART + 1 + length(name))
      }
      print (target == "" ? "." : target)
    }
  }')"
[ -n "$targets" ] || exit 0

risky=""
while IFS= read -r t; do
  d="${t//\$\{HOME\}/$HOME}"
  d="${d//\$HOME/$HOME}"
  case "$d" in
    *'$'* | *'`'* | *'*'* | *'?'* | -) risky="$t"; break ;;
  esac
  case "$d" in
    "~") d="$HOME" ;;
    "~/"*) d="$HOME/${d#\~/}" ;;
    /*) ;;
    *) d="${cwd:-$PWD}/$d" ;;
  esac
  [ -d "$d" ] || { risky="$t"; break; }
done <<EOF
$targets
EOF
[ -n "$risky" ] || exit 0

cat >&2 <<EOF
Refused: a part of this command after a ; or a line break still runs when
cd $risky fails, which this hook cannot rule out, and it then runs in the
start directory, inside a subshell too. In a shared checkout that directory
holds another session's branch. Make every part depend on the cd:

  (cd <dir> || exit 1; first; second)

or join the parts with &&, or use the tool's own directory flag, such as
git -C. A directory that another call creates is created in an earlier
message, never in one sent alongside this call.
EOF
exit 2
