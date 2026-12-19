#!/usr/bin/env bash

# Deletes branches on a repository's origin remote that were the head of a
# closed or merged pull request opened by the account gh is signed in to, only
# when nothing would be lost, by the test git-prune-gone-branches.sh applies
# to local branches: every commit, or a patch-equivalent one, is already on
# the base remote's default branch or in such a pull request, whose head
# GitHub keeps. A branch no pull request came from goes too when every commit
# on it that the default branch lacks has the repository's git user.email as
# its author and sits in the default branch or in a pull request of the same
# account, open ones included. It refuses the default branch, a protected
# branch, a branch with an open pull request and any branch a pull request was
# ever made into.
# Deleted names and hashes go to claude-code-deleted-remote-branches.log in
# the git directory, with the push that brings each one back.
#
#   delete-leftover-branch.sh [-C <repo>] [--dry-run] <branch>...
#
# Exits 0 when every named branch was deleted, or would be with --dry-run.

set -u

repo="$PWD"
dry_run=0
branches=()
while [ $# -gt 0 ]; do
  case "$1" in
    -C) repo="${2:?-C needs a directory}"; shift 2 ;;
    --dry-run) dry_run=1; shift ;;
    -h|--help) sed -n '3,/^# Exits/p' "$0"; exit 0 ;;
    -*) printf 'unknown option %s\n' "$1" >&2; exit 2 ;;
    *) branches+=("${1#origin/}"); shift ;;
  esac
done
[ "${#branches[@]}" -gt 0 ] || { sed -n '/^#   delete-leftover-branch.sh /p' "$0" >&2; exit 2; }

common_dir="$(git -C "$repo" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || {
  printf 'not a git repository: %s\n' "$repo" >&2
  exit 2
}
git -C "$repo" remote get-url origin >/dev/null 2>&1 || { printf 'no origin remote\n' >&2; exit 2; }

ssh_command="${GIT_SSH_COMMAND:-$(git -C "$repo" config core.sshCommand 2>/dev/null || echo ssh)}"
quiet_git() {
  GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=true GIT_SSH_COMMAND="$ssh_command -o BatchMode=yes" \
    git -C "$repo" "$@" </dev/null
}

base_remote=origin
git -C "$repo" remote get-url upstream >/dev/null 2>&1 && base_remote=upstream
quiet_git fetch --quiet --prune origin >/dev/null 2>&1 || { printf 'fetch from origin failed\n' >&2; exit 2; }
[ "$base_remote" = origin ] || quiet_git fetch --quiet --prune "$base_remote" >/dev/null 2>&1

default_ref="$(git -C "$repo" symbolic-ref -q "refs/remotes/$base_remote/HEAD" 2>/dev/null)"
if [ -z "$default_ref" ]; then
  default_name="$(quiet_git ls-remote --symref "$base_remote" HEAD 2>/dev/null | sed -n 's#^ref: refs/heads/\([^[:space:]]*\).*#\1#p')"
  [ -n "$default_name" ] && default_ref="refs/remotes/$base_remote/$default_name"
fi
git -C "$repo" show-ref --verify -q "$default_ref" 2>/dev/null || {
  printf 'cannot tell the default branch of %s\n' "$base_remote" >&2
  exit 2
}
default_branch="${default_ref#refs/remotes/"$base_remote"/}"
origin_default="$default_branch"
if [ "$base_remote" != origin ]; then
  origin_default="$(git -C "$repo" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)"
  origin_default="${origin_default#origin/}"
  [ -n "$origin_default" ] || origin_default="$(quiet_git ls-remote --symref origin HEAD 2>/dev/null | sed -n 's#^ref: refs/heads/\([^[:space:]]*\).*#\1#p')"
  [ -n "$origin_default" ] || { printf 'cannot tell the default branch of origin\n' >&2; exit 2; }
fi

github_slug() {
  local url
  url="$(git -C "$repo" remote get-url "$1" 2>/dev/null)" || return 1
  case "$url" in *github.com[:/]*) ;; *) return 1 ;; esac
  url="${url##*github.com[:/]}"
  url="${url%/}"
  url="${url%.git}"
  case "$url" in */*/*|*/|/*) return 1 ;; */*) printf '%s\n' "$url" ;; *) return 1 ;; esac
}
base_slug="$(github_slug "$base_remote")" || base_slug=""
head_slug="$(github_slug origin)" || head_slug=""
gh_api() { GH_PROMPT_DISABLED=1 gh api "$@" 2>/dev/null; }
me="$(gh_api user --jq .login)"
[ -n "$me" ] || { printf 'cannot tell the GitHub account gh is signed in to\n' >&2; exit 2; }

plural() { [ "$1" -eq 1 ] && printf '%s' "$2" || printf '%s' "$3"; }

fetch_pr_head() {
  git -C "$repo" cat-file -e "$2^{commit}" 2>/dev/null && return 0
  quiet_git fetch --quiet --no-tags --no-write-fetch-head "$base_remote" "refs/pull/$1/head" >/dev/null 2>&1
  git -C "$repo" cat-file -e "$2^{commit}" 2>/dev/null
}

# How many commits on $2 that the default branch lacks have no patch-equivalent
# commit on $1. Merges count as unmatched, since git cherry skips them and their
# resolutions.
unmatched() {
  local marks merges
  marks="$(git -C "$repo" cherry "$1" "$2" "$default_ref" 2>/dev/null)" || return 1
  merges="$(git -C "$repo" rev-list --count --merges "$1..$2" "^$default_ref" 2>/dev/null)" || return 1
  printf '%s\n' "$(( $(printf '%s\n' "$marks" | grep -c '^+') + merges ))"
}

# The verdict for a branch no pull request came from, such as a follow-up
# branch another pull request took in. Commits by any other author make it a
# teammate's branch, which stays.
judge_unpaired() {
  local name="$1" hash="$2" mine others envs mine_prs state merged pr_hash number kind left
  # A deployment branch such as stag can hold nothing but the user's commits
  # from an open pull request, and no pull request needs to go into it.
  case "$name" in
    main|master|trunk|dev|develop|development|stag|stage|staging|test|testing|qa|uat|canary|preprod|prod|production|live|gh-pages|release|release/*|releases/*)
      printf 'keep\tno pull request found, and its name reads as a long-lived branch\n'
      return ;;
  esac
  envs="$(gh_api "repos/$head_slug/environments" --jq '.environments[].name')" || envs=""
  if printf '%s\n' "$envs" | grep -qixF "$name"; then
    printf 'keep\tno pull request found, and it is a GitHub environment\n'
    return
  fi
  if git -C "$repo" merge-base --is-ancestor "$hash" "$default_ref" 2>/dev/null; then
    printf 'delete\ton %s/%s, no pull request of its own\n' "$base_remote" "$default_branch"
    return
  fi
  if [ "$(unmatched "$default_ref" "$hash")" = 0 ]; then
    printf 'delete\tpatches on %s/%s, no pull request of its own\n' "$base_remote" "$default_branch"
    return
  fi
  mine="$(git -C "$repo" config user.email)"
  if [ -z "$mine" ]; then
    printf 'keep\tno pull request found, and no git user.email to tell whose commits it holds\n'
    return
  fi
  others="$(git -C "$repo" log --format='%ae%x09%an' "$default_ref..$hash" 2>/dev/null \
    | awk -F '\t' -v me="$mine" '$1 != me { print $2 }' | sort -u | paste -sd, -)"
  if [ -n "$others" ]; then
    printf 'keep\tno pull request found, and it holds commits by %s\n' "$others"
    return
  fi
  mine_prs="$(gh_api -X GET "repos/$base_slug/pulls" -f state=all -f sort=updated -f direction=desc -f per_page=50 \
    --jq ".[] | select(.user.login == \"$me\") | \"\(.state)\t\(.merged_at != null)\t\(.head.sha)\t\(.number)\"")" || {
    printf 'keep\tpull request lookup failed\n'
    return
  }
  while IFS="$(printf '\t')" read -r state merged pr_hash number; do
    [ -n "$number" ] || continue
    kind="$state"
    [ "$merged" = true ] && kind=merged
    fetch_pr_head "$number" "$pr_hash" || continue
    if git -C "$repo" merge-base --is-ancestor "$hash" "$pr_hash" 2>/dev/null; then
      printf 'delete\tin %s pull request #%s, no pull request of its own\n' "$kind" "$number"
      return
    fi
    left="$(unmatched "$pr_hash" "$hash")" || left=""
    if [ "$left" = 0 ]; then
      printf 'delete\tpatches in %s pull request #%s, no pull request of its own\n' "$kind" "$number"
      return
    fi
  done <<PRS
$mine_prs
PRS
  printf 'keep\tno pull request found, and none of yours holds all of it\n'
}

# Prints "delete<TAB>reason" or "keep<TAB>reason" for one branch on origin.
judge() {
  local name="$1" hash="$2"
  local prs state merged pr_hash number author kind left note="" protected slug bases
  if [ "$name" = "$default_branch" ] || [ "$name" = "$origin_default" ]; then
    printf 'keep\tthe default branch\n'
    return
  fi
  if [ -z "$base_slug" ] || [ -z "$head_slug" ]; then
    printf 'keep\tnot on GitHub\n'
    return
  fi
  protected="$(gh_api "repos/$head_slug/branches/$name" --jq .protected)" || {
    printf 'keep\tbranch lookup failed\n'
    return
  }
  if [ "$protected" = true ]; then
    printf 'keep\tprotected branch\n'
    return
  fi
  # A branch pull requests were ever made into, such as stag or master, is a
  # long-lived one that deployments may follow, even when its commits are all
  # on the default branch.
  for slug in "$head_slug" "$base_slug"; do
    bases="$(gh_api -X GET "repos/$slug/pulls" -f state=all -f per_page=5 -f "base=$name" \
      --jq '[.[].number] | map("#\(.)") | join(", ")')" || {
      printf 'keep\tpull request lookup failed\n'
      return
    }
    if [ -n "$bases" ]; then
      printf 'keep\tbase of pull request %s\n' "$bases"
      return
    fi
  done
  prs="$(gh_api -X GET "repos/$base_slug/pulls" -f state=all -f per_page=20 -f "head=${head_slug%%/*}:$name" \
    --jq '.[] | "\(.state)\t\(.merged_at != null)\t\(.head.sha)\t\(.number)\t\(.user.login)"')" || {
    printf 'keep\tpull request lookup failed\n'
    return
  }
  if [ -z "$prs" ]; then
    judge_unpaired "$name" "$hash"
    return
  fi
  while IFS="$(printf '\t')" read -r state merged pr_hash number author; do
    if [ "$state" = open ]; then
      printf 'keep\topen pull request #%s\n' "$number"
      return
    fi
    # A teammate's branch is theirs to delete, even when nothing would be lost.
    if [ "$author" != "$me" ]; then
      printf 'keep\tpull request #%s by %s\n' "$number" "$author"
      return
    fi
  done <<PRS
$prs
PRS
  if git -C "$repo" merge-base --is-ancestor "$hash" "$default_ref" 2>/dev/null; then
    printf 'delete\ton %s/%s\n' "$base_remote" "$default_branch"
    return
  fi
  if [ "$(unmatched "$default_ref" "$hash")" = 0 ]; then
    printf 'delete\tpatches on %s/%s\n' "$base_remote" "$default_branch"
    return
  fi
  while IFS="$(printf '\t')" read -r state merged pr_hash number author; do
    kind=closed
    [ "$merged" = true ] && kind=merged
    if ! fetch_pr_head "$number" "$pr_hash"; then
      [ -n "$note" ] || note="head of $kind pull request #$number not fetched"
      continue
    fi
    if [ "$pr_hash" = "$hash" ] || git -C "$repo" merge-base --is-ancestor "$hash" "$pr_hash" 2>/dev/null; then
      printf 'delete\thead of %s pull request #%s\n' "$kind" "$number"
      return
    fi
    left="$(unmatched "$pr_hash" "$hash")" || left=""
    if [ "$left" = 0 ]; then
      printf 'delete\tpatches in %s pull request #%s\n' "$kind" "$number"
      return
    fi
    [ -n "$note" ] || note="ahead of $kind pull request #$number${left:+ by $left $(plural "$left" commit commits)}"
  done <<PRS
$prs
PRS
  printf 'keep\t%s\n' "$note"
}

log="$common_dir/claude-code-deleted-remote-branches.log"
tab="$(printf '\t')"
status=0
for name in "${branches[@]}"; do
  hash="$(git -C "$repo" rev-parse --verify -q "refs/remotes/origin/$name^{commit}")" || {
    printf 'kept origin/%s (no such branch on origin)\n' "$name"
    status=1
    continue
  }
  verdict="$(judge "$name" "$hash")"
  reason="${verdict#*"$tab"}"
  if [ "${verdict%%"$tab"*}" != delete ]; then
    printf 'kept origin/%s (%s)\n' "$name" "$reason"
    status=1
    continue
  fi
  if [ "$dry_run" -eq 1 ]; then
    printf 'would delete origin/%s at %s (%s)\n' "$name" "$hash" "$reason"
    continue
  fi
  # The lease refuses the delete if someone pushed to the branch since the fetch.
  if quiet_git push --quiet --force-with-lease="refs/heads/$name:$hash" origin ":refs/heads/$name" >/dev/null 2>&1; then
    printf '%s\torigin\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$name" "$hash" "$reason" >> "$log"
    printf 'deleted origin/%s at %s (%s); restore with: git push origin %s:refs/heads/%s\n' \
      "$name" "$hash" "$reason" "$hash" "$name"
  else
    printf 'kept origin/%s (the push that deletes it failed)\n' "$name"
    status=1
  fi
done
exit "$status"
