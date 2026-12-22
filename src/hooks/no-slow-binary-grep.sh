#!/usr/bin/env bash

# Claude Code PreToolUse hook for Bash. Refuses two greps whose quoted pattern
# holds a counted window. The first is grep, egrep, ggrep or ugrep with -a or
# --text and a pattern that opens with one, such as '.\{600\}NAME',
# '.{0,120}NAME' or '[^;]\{0,400\}NAME'. On a large binary such as the Claude
# Code build, ugrep and /usr/bin/grep alike run it for minutes, past the Bash
# tool's timeout. The second is the Bash tool's own grep, which is ugrep, with
# a window on each side of a word, such as '.{0,200}NAME.{0,200}', and no -P.
# ugrep stops on it with "exceeds complexity limits" and prints no match, which
# reads as nothing found where stderr is dropped. Heredoc bodies are not looked
# at.

set -u

command -v jq >/dev/null 2>&1 || exit 0
cmd="$(jq -r '.tool_input.command // empty' 2>/dev/null)" || exit 0
case "$cmd" in *grep*) ;; *) exit 0 ;; esac
cmd="${cmd%%<<*}"
cmd="${cmd//\\$'\n'/ }"

# One simple command a line, each quoted string in it as @W@ when it opens with
# a window, @T@ when one of its alternatives holds two that ugrep refuses, and
# _ otherwise.
parts="$(printf '%s' "$cmd" | awk '
  function mark(s, m, b, i) {
    m = s ~ /^([.]|\[[^]]*\])\\?[{]/ ? "@W@" : ""
    gsub(/\\[(]/, "(", s); gsub(/\\[)]/, ")", s); gsub(/\\[|]/, "|", s)
    while (gsub(/[(][^(){}]*[)]/, "_", s)) {}
    for (i = split(s, b, "|"); i > 0; i--)
      if (b[i] ~ /[{][0-9]*,([3-9][0-9]|[0-9][0-9][0-9]+)\\?[}].*[{][0-9]*,([2-9][0-9]|[0-9][0-9][0-9]+)\\?[}]/) return m "@T@"
    return m == "" ? "_" : m
  }
  BEGIN { RS = "\001" }
  {
    n = length($0)
    for (i = 1; i <= n; i++) {
      c = substr($0, i, 1)
      if (q == "\047") {
        if (c == q) { out = out mark(w); q = "" } else w = w c
      } else if (c == "\\") {
        if (q == "") out = out "_"; else w = w c substr($0, i + 1, 1)
        i++
      } else if (q == "\"") {
        if (c == q) { out = out mark(w); q = "" }
        else if (substr($0, i, 2) == "$(") { out = out "_\n"; q = ""; d++; open[d] = 0; i++ }
        else w = w c
      } else if (c == "\047" || c == "\"") { q = c; w = "" }
      else if (c == ")" && d && !open[d]) { out = out "\n"; q = "\""; w = ""; d-- }
      else {
        if (c == "(") open[d]++
        if (c == ")") open[d]--
        out = out (c ~ /[;&|()`]/ ? "\n" : c)
      }
    }
    print out
  }')"
case "$parts" in *@[WT]@*) ;; *) exit 0 ;; esac

sp='[[:space:]]'
grep_word="(^|$sp)([^[:space:]]*/)?(e|g|u)?grep($sp|\$)"
text_flag="$sp(-[[:alnum:]]*a[[:alnum:]]*|--text|--binary-files=text)($sp|\$)"
if printf '%s\n' "$parts" | grep '@W@' | grep -E "$grep_word" | grep -Eq "$text_flag"; then
  cat >&2 <<'MSG'
Refused by ~/.claude/hooks/no-slow-binary-grep.sh: a grep -a pattern that
opens with a counted window, such as '.\{600\}NAME' or '[^;]\{0,400\}NAME',
runs for minutes on a large binary such as the Claude Code build, past the
Bash tool's timeout, with ugrep and /usr/bin/grep alike and LC_ALL=C or not.
For the text after a name, put the name first, as in 'NAME.\{0,200\}', with
a count of 255 or less for /usr/bin/grep. For the text before it, take the
byte offsets of the name as a fixed string, then print around each one:

  LC_ALL=C grep -a -b -o -F NAME "$CLAUDE_CODE_EXECPATH" | cut -d: -f1 | head
  dd if="$CLAUDE_CODE_EXECPATH" bs=1 skip=$((OFFSET - 600)) count=1200 \
    2>/dev/null | LC_ALL=C tr -c '[:print:]' .
MSG
  exit 2
fi

lead="^$sp*((do|then|else|elif|if|while|until|time|!|\\{)$sp+|[[:alnum:]_]+=[^[:space:]]*$sp+)*"
perl_flag="$sp(-[[:alnum:]]*P[[:alnum:]]*|--perl-regexp)($sp|\$)"
printf '%s\n' "$parts" | grep '@T@' | grep -E "${lead}grep$sp" | grep -Evq "$perl_flag" || exit 0
cat >&2 <<'MSG'
Refused by ~/.claude/hooks/no-slow-binary-grep.sh: the Bash tool's grep is
ugrep, which stops with "exceeds complexity limits" on a counted window on
each side of a word, such as '.{0,200}NAME.{0,200}', and prints no match even
where there is one. Use rg, with braces, bars and parentheses unescaped:

  rg -o '.{0,200}NAME.{0,200}' <file>

rg needs no -E or -r, which mean other things to it, takes -I in place of -h to
leave file names out, and skips hidden files inside a folder without --hidden.
grep -oP takes the pattern too, but far slower.
MSG
exit 2
