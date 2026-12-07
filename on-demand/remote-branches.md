---
trigger: tool :: ^Bash$ :: git[[:space:]]+(-C[[:space:]]+[^[:space:]"]+[[:space:]]+)?push[^"&;|]*(--delete|[[:space:]]-d[[:space:]]|[[:space:]]:[^[:space:]"]) :: block
trigger: prompt :: (delete|remove|poist[ao])[^.]{0,40}(branch|haara)|leftover branch
---

# Deleting branches on GitHub

The user, 2026-12-07: "cant  i add an exception so you can delete leftover branches behalf of me",
then "a, guarded command", picked over a plain allow rule for `git push origin --delete`.

- A branch on a repository's GitHub remote that a session wants gone, such as the head of a closed
  or merged pull request, is deleted with `~/.claude/hooks/delete-leftover-branch.sh <branch>...`,
  run bare in the checkout or with `-C <repo>` as its first argument, never with `git push --delete`
  or a push of an empty ref. An allow rule for that command in `~/.claude/settings.json` lets it
  past the auto mode check, so the deletion needs no step from the user.
- It deletes only a branch that was the head of a closed or merged pull request the user opened,
  as the account `gh` is signed in to, and whose every commit, or a patch-equivalent one, is on the
  default branch or in such a pull request, whose head GitHub keeps. It keeps the default branch, a
  protected branch, a branch with an open pull request, a teammate's branch and any branch a pull
  request was ever made into, such as a deployment branch, and prints the reason for each.
  `--dry-run` prints the verdicts and deletes nothing.
- A branch it keeps stays: the reply names it with the reason and the user's own command to delete
  it, and makes no second try another way.
- Each deletion goes to `claude-code-deleted-remote-branches.log` in the git directory, and the
  command prints the push that restores the branch.
