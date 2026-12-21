#!/usr/bin/env bash

# Claude Code PostToolUse hook for Bash. After a command that made a git
# commit in a repository where someone else commits too, it names each code
# file of the commit that added 5 or more comment lines, at least 5% of its
# added lines and 3 or more times the share of the file before, or for a new
# file of the code files beside it that comment the same way. It backs the
# first bullet of Comments in CLAUDE.md and refuses nothing. Blank lines count
# in neither share, and a merge or a first commit is left alone.
#
# The repository is the one named by git -C before commit, else by the first
# cd in the command, else the session's working directory. Each commit is
# looked at once.

set -u

command -v jq >/dev/null 2>&1 || exit 0
input="$(cat)"
command="$(jq -r '.tool_input.command // empty' <<<"$input" 2>/dev/null)"
cwd="$(jq -r '.cwd // empty' <<<"$input" 2>/dev/null)"
[ -n "$command" ] || exit 0

sp='[[:space:]]'
arg="(\"[^\"]*\"|'[^']*'|[^[:space:];&|()]+)"
hit="$(printf '%s\n' "$command" | grep -Eo "git($sp+-[Cc]$sp+$arg)*$sp+commit($sp|\$)" | head -n 1)"
[ -n "$hit" ] || exit 0
dir="$(printf '%s\n' "$hit" | grep -Eo -- "-C$sp+$arg" | head -n 1 | sed -E "s/^-C$sp+//")"
[ -n "$dir" ] || dir="$(printf '%s\n' "$command" | grep -Eo "(^|[;&|(])$sp*cd$sp+$arg" | head -n 1 |
  sed -E "s/^[;&|(]?$sp*cd$sp+//")"
case "$dir" in
  \"*\" | \'*\') dir="${dir:1:${#dir}-2}" ;;
esac
case "$dir" in
  "~" | "~/"*) dir="$HOME${dir#"~"}" ;;
esac
base="${cwd:-${CLAUDE_PROJECT_DIR:-$PWD}}"
case "$dir" in
  "") dir="$base" ;;
  /*) ;;
  *) dir="$base/$dir" ;;
esac

top="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)" || exit 0
git -C "$top" rev-parse -q --verify HEAD^ >/dev/null 2>&1 || exit 0
[ "$(git -C "$top" rev-list --parents -n 1 HEAD | wc -w)" -eq 2 ] || exit 0
now="$(date +%s)"
made="$(git -C "$top" log -1 --format=%ct HEAD 2>/dev/null)"
[ -n "$made" ] && [ $((now - made)) -le 300 ] || exit 0

cache="$HOME/Library/Caches"
[ -d "$cache" ] || cache="${XDG_CACHE_HOME:-$HOME/.cache}"
state_dir="${COMMENT_DENSITY_STATE_DIR:-$cache/claude-comment-density}"
mkdir -p "$state_dir" 2>/dev/null || exit 0
seen="$state_dir/seen"
head="$(git -C "$top" rev-parse HEAD)"
grep -qxF -- "$head" "$seen" 2>/dev/null && exit 0
{ tail -n 499 "$seen" 2>/dev/null; printf '%s\n' "$head"; } >"$seen.tmp" && mv "$seen.tmp" "$seen"

me_name="$(git -C "$top" config user.name 2>/dev/null)"
me_mail="$(git -C "$top" config user.email 2>/dev/null)"
git -C "$top" log -n 500 --format='%an%x09%ae' HEAD 2>/dev/null |
  awk -F '\t' -v n="$me_name" -v m="$(printf '%s' "$me_mail" | tr '[:upper:]' '[:lower:]')" '
    $1 != n && tolower($2) != m && $1 !~ /\[bot\]|^GitHub$|dependabot|renovate/ { found = 1; exit }
    END { exit !found }' || exit 0

kind_of() {
  case "${1##*.}" in
    ts | tsx | mts | cts | js | jsx | mjs | cjs | rs | go | java | kt | kts | swift | c | h | cc | cpp | cxx | hpp | \
      cs | php | scala | dart | groovy | css | scss | less | vue | svelte) echo c ;;
    py | sh | bash | zsh | rb | pl | ex | exs | nix | r | R) echo hash ;;
    lua | sql | hs | elm) echo dash ;;
  esac
}
# Prints the non-blank lines and the comment lines of its input; with -v diff=1 only the added lines of a diff.
count='
  function comment(s) {
    sub(/^[ \t]+/, "", s)
    if (kind == "c") return s ~ /^(\/\/|\/\*|\*|<!--)/
    if (kind == "hash") return s ~ /^#/ && s !~ /^#!/
    return s ~ /^--/
  }
  diff && /^\+\+\+ / { next }
  diff && !/^\+/ { next }
  { s = diff ? substr($0, 2) : $0 }
  s ~ /^[ \t]*$/ { next }
  { lines++; if (comment(s)) comments++ }
  END { print lines + 0, comments + 0 }'

found=""
while IFS=$'\t' read -r status file; do
  case "$file" in node_modules/* | */node_modules/* | dist/* | */dist/* | build/* | */build/* | vendor/* | */vendor/*) continue ;; esac
  kind="$(kind_of "$file")"
  [ -n "$kind" ] || continue
  read -r added comments < <(git -C "$top" diff --no-color --no-ext-diff -U0 HEAD^ HEAD -- "$file" |
    awk -v kind="$kind" -v diff=1 "$count")
  [ "$comments" -ge 5 ] && [ $((comments * 100)) -ge $((added * 5)) ] || continue
  if [ "$status" = M ]; then
    read -r lines before < <(git -C "$top" show "HEAD^:$file" 2>/dev/null | awk -v kind="$kind" "$count")
    where="the file before"
  else
    folder="$(dirname "$file")"
    [ "$folder" = . ] && folder="" || folder="$folder/"
    read -r lines before < <(git -C "$top" ls-tree HEAD^ -- "${folder:-.}" 2>/dev/null |
      awk -F '\t' '$1 ~ / blob / { print $2 }' |
      while IFS= read -r sibling; do [ "$(kind_of "$sibling")" = "$kind" ] && printf '%s\n' "$sibling"; done |
      head -n 50 | while IFS= read -r sibling; do git -C "$top" show "HEAD^:$sibling" 2>/dev/null; done |
      awk -v kind="$kind" "$count")
    where="the files beside it"
  fi
  [ "$lines" -gt 0 ] || continue
  [ $((comments * lines)) -ge $((3 * before * added)) ] || continue
  share="$(awk -v c="$comments" -v a="$added" 'BEGIN { printf "%.0f", 100 * c / a }')"
  local_share="$(awk -v c="$before" -v a="$lines" 'BEGIN { s = sprintf("%.1f", 100 * c / a); sub(/\.0$/, "", s); print s }')"
  found="$found- $file: $comments of $added added lines are comments ($share%), $where $local_share%"$'\n'
done < <(git -C "$top" diff --no-color --no-ext-diff --diff-filter=AM --name-status HEAD^ HEAD 2>/dev/null)
[ -n "$found" ] || exit 0

short="$(git -C "$top" rev-parse --short HEAD)"
jq -n --arg c "Comment density: commit $short adds comments at 3 or more times the local share, which the Comments rule in ~/.claude/CLAUDE.md, \"Match the comment density of the file being edited and the files beside it\", calls a review finding:
${found}Cut each of these files to what the code cannot say, such as an external constraint, a workaround or an invariant, and move reasoning meant for a reviewer to the commit message or the PR body, in a follow-up commit on this branch. Keep a file as it is only when every comment in it is of that kind." \
  '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $c}}'
