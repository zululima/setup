#!/usr/bin/env bash

# Claude Code PreToolUse hook on Bash. Before a command that branches,
# rebases, merges, hard-resets or adds a worktree from an origin/ or upstream/
# ref, or that only reads one, as git log and git show do, it runs
# git-fetch-prune.sh and waits for it, so the command starts from fresh
# remote-tracking refs. It skips the fetch when the repository fetched in the
# last 2 minutes, 15 before a read, and when the command fetches or pulls
# itself outside the Bash sandbox, which hides the SSH key. A soft or mixed
# reset is left alone: it keeps the tree on hand, so a ref that moved under it
# would turn the new commits into reverts. It prints nothing and never blocks.
#
# The repository is the one named by git -C before the command, else by the
# first cd in the command, else the session's working directory. A folder
# given as a variable is looked up where the command sets it.

set -u

input="$(cat)"
command="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)"
case "$command" in *origin/* | *upstream/*) ;; *) exit 0 ;; esac
cwd="$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)"

sp='[[:space:]]'
arg='("[^"]*"|[^[:space:];&|()]+)'
git_c="(^|[;&|(])$sp*git($sp+-C$sp+$arg)?$sp+"
reads='(log|show|diff|grep|rev-parse|rev-list|merge-base|ls-tree|archive|cat-file)'

with_remote_ref() {
  printf '%s\n' "$command" | grep -Eo "$git_c$1($sp[^;&|()]*)?" |
    grep -E "($sp|[\"'^]|\.\.|remotes/)(origin|upstream)/" | head -n 1
}
interval=2
call="$(with_remote_ref '(switch|checkout|rebase|merge|worktree)')"
[ -n "$call" ] || call="$(with_remote_ref "reset$sp[^;&|()]*--hard")"
[ -n "$call" ] || { interval=15 && call="$(with_remote_ref "$reads")"; }
[ -n "$call" ] || exit 0

# settings.json lets a call run outside the sandbox when it is git commands
# alone, with no -C.
git_alone="git$sp+[a-z](2>&1|[^|;&])*"
git_alone="^$git_alone((&&|;)$sp*$git_alone)*\$"
if printf '%s\n' "$command" | grep -Eq "$git_c(fetch|pull)($sp|\$)"; then
  [[ $command =~ $git_alone ]] && exit 0
  printf '%s' "$input" | jq -e '.tool_input.dangerouslyDisableSandbox == true' >/dev/null 2>&1 && exit 0
fi

dir="$(printf '%s\n' "$call" | sed -nE "s/^[;&|(]?$sp*git$sp+-C$sp+$arg$sp.*/\1/p")"
[ -n "$dir" ] || dir="$(printf '%s\n' "$command" | grep -Eo "(^|[;&|(])$sp*cd$sp+$arg" | head -n 1 |
  sed -E "s/^[;&|(]?$sp*cd$sp+//")"
variable='^\$\{?([A-Za-z_][A-Za-z0-9_]*)\}?(/.*)?$'
for _ in 1 2 3; do
  dir="${dir//[\"\']/}"
  [[ $dir =~ $variable ]] || break
  name="${BASH_REMATCH[1]}" rest="${BASH_REMATCH[2]}"
  value="$(printf '%s\n' "$command" | grep -Eo "(^|[;&|(]|$sp)$name=$arg" | head -n 1)"
  value="${value#*=}"
  dir="${value:-${!name:-/nonexistent}}$rest"
done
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
# A fetch that failed leaves FETCH_HEAD new and empty.
fetch_head="$(git -C "$top" rev-parse --path-format=absolute --git-path FETCH_HEAD 2>/dev/null)"
[ -n "$(find "$fetch_head" -mmin "-$interval" -size +0 2>/dev/null)" ] && exit 0

CLAUDE_PROJECT_DIR="$top" CLAUDE_GIT_FETCH_INTERVAL_MINUTES="$interval" \
  "$(dirname "$0")/git-fetch-prune.sh" </dev/null
exit 0
