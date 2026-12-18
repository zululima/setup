#!/usr/bin/env bash

# Claude Code PreToolUse hook for Bash. zsh reads a colon and a letter after an
# unbraced variable, as in $ref:src, as a modifier such as :s, :c, :h or :t, so
# the command fails with bad substitution or gets another argument than the
# one written, without a word. Where the Bash tool runs zsh, this refuses such
# a command and shows the braced form. Single quotes and heredoc bodies are not
# looked at.

set -u
case "${SHELL:-}" in */zsh) ;; *) exit 0 ;; esac
command -v jq >/dev/null 2>&1 || exit 0
cmd="$(jq -r '.tool_input.command // empty' 2>/dev/null)" || exit 0
case "$cmd" in *'$'*:*) ;; *) exit 0 ;; esac
cmd="${cmd%%<<*}"

hit="$(printf '%s' "$cmd" | awk '
  BEGIN { RS = "\001" }
  {
    s = ""; q = ""; n = length($0)
    for (i = 1; i <= n; i++) {
      c = substr($0, i, 1)
      if (q != "\047" && c == "\\") { s = s "__"; i++; continue }
      if (q == "" && (c == "\047" || c == "\"")) q = c
      else if (q != "" && c == q) q = ""
      else if (q == "\047") c = "_"
      s = s c
    }
    if (match(s, /\$[A-Za-z_][A-Za-z0-9_]*:[aAcehlPqQrstu]/)) {
      w = substr($0, RSTART)
      sub("[ \t\n;&|()<>\"\047`].*", "", w)
      print w
    }
  }')"
[ -n "$hit" ] || exit 0
name="${hit%%:*}"
braced="\${${name#\$}}:${hit#*:}"

cat >&2 <<EOF
Refused by ~/.claude/hooks/zsh-colon-modifier.sh: the Bash tool runs zsh, and
zsh reads what follows the colon here as a modifier, such as :s, :c, :h or :t:
$hit. That fails with bad substitution or changes the value without a word, so
the command gets another argument than the one written. Brace the name:
$braced
EOF
exit 2
