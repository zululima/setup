---
trigger: tool :: ^Bash$ :: git[[:space:]]+(-C[[:space:]]+[^[:space:]"]+[[:space:]]+)?push[^"&;|]*(--delete|[[:space:]]-d[[:space:]]|[[:space:]]:[^[:space:]"]) :: block
trigger: prompt :: (delete|remove|poist[ao])[^.]{0,40}(branch|haara)|leftover branch
trigger: prompt :: (missing|gone|lost|disappeared|restore|bring back|kadon|hävi|palauta)[^.]{0,40}(branch|haara)|(branch|haara)[^.]{0,40}(missing|gone|lost|disappeared|kadon|hävi)
---

# Deleting branches on GitHub

The user, 2026-12-07: "cant  i add an exception so you can delete leftover branches behalf of me",
then "a, guarded command", picked over a plain allow rule for `git push origin --delete`.

- A branch on a repository's GitHub remote that a session wants gone, such as the head of a closed
  or merged pull request, is deleted with `~/.claude/hooks/delete-leftover-branch.sh <branch>...`,
  run bare in the checkout or with `-C <repo>` as its first argument, never with `git push --delete`
  or a push of an empty ref. An allow rule for that command in `~/.claude/settings.json` lets it
  past the auto mode check, so the deletion needs no step from the user.
- It deletes a branch that was the head of a closed or merged pull request the user opened, as the
  account `gh` is signed in to, and whose every commit, or a patch-equivalent one, is on the
  default branch or in such a pull request, whose head GitHub keeps. It also deletes a branch no
  pull request came from, such as a follow-up branch another pull request took in, when every
  commit on it that the default branch lacks has the repository's git `user.email` as its author
  and is on the default branch or in a pull request of the user's, open ones included. It keeps the
  default branch, a protected branch, a branch with an open pull request, a teammate's branch, any
  branch a pull request was ever made into, and a branch with no pull request whose name reads as a
  deployment or release branch, such as stag, or names a GitHub environment, and prints the reason
  for each. `--dry-run` prints the verdicts and deletes nothing.
- A branch it keeps stays: the reply names it with the reason and the user's own command to delete
  it, and makes no second try another way.
- Each deletion goes to `claude-code-deleted-remote-branches.log` in the git directory, and the
  command prints the push that restores the branch.

# Local branches the start hook deleted

- `~/.claude/hooks/git-prune-gone-branches.sh`, which `~/.claude/CLAUDE.md` describes, writes each
  deletion down. Deleted names and hashes go to `claude-code-deleted-branches.log` in the git
  directory, and `git branch <name> <hash>` brings one back.
