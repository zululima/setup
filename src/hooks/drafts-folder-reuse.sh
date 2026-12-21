#!/usr/bin/env bash

# Claude Code PreToolUse hook for Bash and Write. A later turn or session of
# the same work adds to the folders an earlier one made, which may since have
# moved to an archive. When a call names a folder under ~/.claude/drafts or
# ~/Downloads that does not exist yet, this adds the earlier folders in
# ~/Downloads, ~/Archive, ~/.claude/drafts, ~/.claude/pages and
# ~/.claude/archive whose names share a word of four or more letters with it,
# up to six, most shared words first, once per session and folder. A word that
# more than ten folder names hold, such as a project's prefix, does not count.
# A name with a dot and nothing after it is taken for a file. It refuses
# nothing.

set -u

command -v jq >/dev/null 2>&1 || exit 0
config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
input="$(cat 2>/dev/null)"
session="$(jq -r '.session_id // empty' <<<"$input" 2>/dev/null)"
case "$session" in "" | */*) exit 0 ;; esac
case "$(jq -r '.tool_name // empty' <<<"$input" 2>/dev/null)" in
  Bash) subject="$(jq -r '.tool_input.command // empty' <<<"$input" 2>/dev/null)" ;;
  Write) subject="$(jq -r '.tool_input.file_path // empty' <<<"$input" 2>/dev/null)" ;;
  *) exit 0 ;;
esac
case "$subject" in *drafts/* | *Downloads/*) ;; *) exit 0 ;; esac

re() { printf '%s' "$1" | sed 's/[][\.*^$+?(){}|]/\\&/g'; }
homes="~|\\\$HOME|\\\$\\{HOME\\}|$(re "$HOME")"
found="$(printf '%s\n' "$subject" |
  grep -oE "(($homes)/(\\.claude/drafts|Downloads)|$(re "$config")/drafts)/[A-Za-z0-9._-]+/?" | awk '!seen[$0]++')"
[ -n "$found" ] || exit 0

cache="$HOME/Library/Caches"
[ -d "$cache" ] || cache="${XDG_CACHE_HOME:-$HOME/.cache}"
state_dir="${DRAFTS_FOLDER_STATE_DIR:-$cache/claude-drafts-folder-reuse}"
mkdir -p "$state_dir" 2>/dev/null || exit 0
find "$state_dir" -type f -mtime +14 -exec rm -f {} + 2>/dev/null
state="$state_dir/$session"

shown() { case "$1" in "$HOME"/*) printf '~%s' "${1#"$HOME"}" ;; *) printf '%s' "$1" ;; esac; }
roots=("$config/drafts" "$HOME/Downloads" "$config/pages" "$HOME/Archive" "$config/archive")
body=""
while IFS= read -r m; do
  name="${m%/}"
  name="${name##*/}"
  case "$m" in */) ;; *) case "$name" in *.*) continue ;; esac ;; esac
  case "$name" in .* | *.) continue ;; esac
  case "$m" in
    */Downloads/*) folder="$HOME/Downloads/$name" ;;
    *) folder="$config/drafts/$name" ;;
  esac
  [ -e "$folder" ] && continue
  grep -qxF -- "$folder" "$state" 2>/dev/null && continue
  printf '%s\n' "$folder" >>"$state"
  near="$(for r in "${roots[@]}"; do
      [ -d "$r" ] || continue
      for f in "$r"/*/; do [ -d "$f" ] && printf '%s\n' "${f%/}"; done
    done | awk -v new="$name" '
    function words(s, out,   n, i, w, a) {
      n = split(tolower(s), a, /[^a-z0-9]+/)
      for (i = 1; i <= n; i++) if (a[i] != "") out[a[i]] = 1
    }
    BEGIN { words(new, mine); for (w in mine) if (length(w) < 4 || w !~ /[a-z]/) delete mine[w] }
    {
      path[NR] = $0; base = $0; sub(/.*\//, "", base)
      split("", have); words(base, have)
      for (w in have) { held[w]++; if (w in mine) key[NR] = key[NR] " " w }
    }
    END {
      for (i = 1; i <= NR; i++) {
        n = split(key[i], k, " "); s = 0
        for (j = 1; j <= n; j++) if (held[k[j]] <= 10) s++
        if (s > 0) printf "%d\t%d\t%s\n", s, i, path[i]
      }
    }' | sort -t "$(printf '\t')" -k1,1nr -k2,2n | head -n 6 | cut -f 3)"
  [ -n "$near" ] || continue
  list=""
  while IFS= read -r f; do list="$list${list:+, }$(shown "$f")"; done <<<"$near"
  body="$body${body:+$'\n\n'}$(shown "$folder") is a new folder. Earlier folders whose names share a word with it: $list. When one of them holds the same work, keep the work there, as ~/.claude/CLAUDE.md says: move it back from an archive, move what this call wrote into it and remove the new folder."
done <<<"$found"
[ -n "$body" ] || exit 0
jq -n --arg c "$body" '{hookSpecificOutput: {hookEventName: "PreToolUse", additionalContext: $c}}'
