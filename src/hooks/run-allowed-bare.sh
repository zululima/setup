#!/usr/bin/env bash

# Claude Code hook for PermissionDenied on Bash and for PostToolBatch. An allow
# rule Bash(<prefix>:*) lets a command through only when nothing follows it,
# and auto mode judges any longer form itself, sometimes refusing it. When auto
# mode refuses a command that starts with an allowed prefix and all that follows
# is a pipe into tail, head, wc or grep, or an ls or a git -C <dir> status, log
# or diff after ;, && or ||, the denial is noted, and once the batch of calls
# ends Claude is told to run the bare command and then the rest. A $, backtick,
# bracket, brace, line break, background & or redirect other than 2>&1 or to
# /dev/null outside single quotes, and a prefix found on PATH whose arguments
# name a .claude path, leave the denial as it stands.

set -u

command -v jq >/dev/null 2>&1 || exit 0
input="$(cat 2>/dev/null)"
sep=$'\037'
IFS="$sep" read -r event session agent cwd < <(
  jq -r '[.hook_event_name, .session_id, .agent_id, .cwd]
    | map(. // "" | tostring | gsub("[\u001f\n]"; " ")) | join("\u001f")' <<<"$input" 2>/dev/null
)
case "${session:-}" in "" | *[^A-Za-z0-9_-]*) exit 0 ;; esac
case "${agent:-}" in *[^A-Za-z0-9_-]*) exit 0 ;; esac
dir="${TMPDIR:-/tmp}/claude-allowed-refused"
marker="$dir/$session${agent:+-$agent}"

if [ "${event:-}" = PostToolBatch ]; then
  [ -f "$marker" ] || exit 0
  { IFS= read -r rule; IFS= read -r bare; IFS= read -r rest; } <"$marker"
  rm -f "$marker"
  [ -n "${bare:-}" ] || exit 0
  note="$(
    printf 'Auto mode refused a command whose start this allow rule in settings.json\n'
    printf 'lets through when nothing follows it:\n\n  %s\n\n' "$rule"
    printf 'Auto mode judges any longer form itself. Run the command as a call of its\n'
    printf 'own, with nothing after it. The Bash tool shows its whole output:\n\n  %s\n' "$bare"
    [ -n "${rest:-}" ] && printf '\nThen run the rest in another call, if it is still needed:\n\n  %s\n' "$rest"
    printf '\n(from ~/.claude/hooks/run-allowed-bare.sh)'
  )"
  jq -n --arg c "$note" '{hookSpecificOutput: {hookEventName: "PostToolBatch", additionalContext: $c}}'
  exit 0
fi

[ "${event:-}" = PermissionDenied ] || exit 0
[ "$(jq -r '.tool_name // empty' <<<"$input" 2>/dev/null)" = Bash ] || exit 0
cmd="$(jq -r '.tool_input.command // empty' <<<"$input" 2>/dev/null)" || exit 0
[ -n "$cmd" ] || exit 0

files=("${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json")
[ -n "$cwd" ] && files+=("$cwd/.claude/settings.json" "$cwd/.claude/settings.local.json")
prefix=""
rule=""
for f in "${files[@]}"; do
  [ -f "$f" ] || continue
  while IFS="$sep" read -r p r; do
    [ -n "$p" ] || continue
    case "$cmd" in
      "$p" | "$p "*) [ ${#p} -gt ${#prefix} ] && { prefix="$p"; rule="$r"; } ;;
    esac
  done < <(jq -r '.permissions.allow[]? | strings | select(test("^Bash\\(.+?(:\\*| \\*)\\)$"))
    | [capture("^Bash\\((?<p>.+?)(:\\*| \\*)\\)$").p, .] | join("\u001f")' "$f" 2>/dev/null)
done
[ -n "$prefix" ] || exit 0

split="$(printf '%s' "$cmd" | awk '
  function blank(t,   p, n) {
    n = length(t)
    while ((p = index(s, t)) > 0) {
      s = substr(s, 1, p - 1) sprintf("%" n "s", "") substr(s, p + n)
      o = substr(o, 1, p - 1) sprintf("%" n "s", "") substr(o, p + n)
    }
  }
  function trim(t) { sub(/^[ \t]+/, "", t); sub(/[ \t]+$/, "", t); return t }
  BEGIN { RS = "\001" }
  {
    o = $0; s = ""; q = ""; n = length(o)
    for (i = 1; i <= n; i++) {
      c = substr(o, i, 1)
      if (q == "\047") { s = s (c == q ? c : "_"); if (c == q) q = ""; continue }
      if (c == "\\") { s = s "__"; i++; continue }
      if (q == "\"") {
        if (c == q) { q = ""; s = s c }
        else s = s ((c == "$" || c == "`") ? c : "_")
        continue
      }
      if (c == "\047" || c == "\"") q = c
      s = s c
    }
    if (q != "" || length(s) != n || s ~ /[$`(){}<\n]/) exit 1
    blank("&>/dev/null"); blank("2>/dev/null"); blank("1>/dev/null"); blank(">/dev/null"); blank("2>&1")
    t = s; gsub(/&&/, "", t)
    if (index(t, ">") || index(t, "&")) exit 1
    m = 0; start = 1
    for (i = 1; i <= n; i++) {
      d = substr(s, i, 2); c = substr(s, i, 1)
      if (d == "&&" || d == "||") { m++; a[m] = start; b[m] = i - 1; op[m + 1] = d; start = i + 2; i++ }
      else if (c == "|" || c == ";") { m++; a[m] = start; b[m] = i - 1; op[m + 1] = c; start = i + 1 }
    }
    m++; a[m] = start; b[m] = n
    if (m == 1) exit 1
    rest = ""
    for (k = 2; k <= m; k++) {
      w0 = trim(substr(s, a[k], b[k] - a[k] + 1))
      if (w0 == "") exit 1
      nw = split(w0, w, /[ \t]+/)
      if (op[k] == "|") { if (w[1] !~ /^(tail|head|wc|grep)$/) exit 1 }
      else {
        if (w[1] != "ls" && !(w[1] == "git" && w[2] == "-C" && nw >= 4 && w[4] ~ /^(status|log|diff)$/)) exit 1
        if (rest == "") rest = trim(substr(o, a[k]))
      }
    }
    printf "%s\001%s", trim(substr(o, a[1], b[1] - a[1] + 1)), rest
  }
')" || exit 0
[ -n "$split" ] || exit 0
bare="${split%%$'\001'*}"
rest="${split#*$'\001'}"
case "$bare" in "$prefix" | "$prefix "*) ;; *) exit 0 ;; esac
case "${prefix%% *}" in
  */*) ;;
  *) case "$bare" in *.claude*) exit 0 ;; esac ;;
esac

mkdir -p "$dir" 2>/dev/null || exit 0
find "$dir" -type f -mtime +2 -delete 2>/dev/null
printf '%s\n%s\n%s\n' "$rule" "$bare" "$rest" >"$marker" 2>/dev/null
exit 0
