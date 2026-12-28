# How a sync.sh run works

Part of the `mirror` skill, whose `SKILL.md` says before which step to read this file.

- `sync.sh` pulls the checkout fast-forward, then reconciles each mirrored file: one the pull
  changed is installed into `~/.claude`, one changed locally is copied into the checkout, and one
  changed on both sides stops the run for a manual merge. A local change put back before its commit
  is put back in the checkout too: `.git/sync-copied` lists the uncommitted checkout copies a run
  took from `~/.claude`, and the run names the git blob that keeps the dropped one. Any other change
  made only in the checkout is installed into `~/.claude`. One missing from `~/.claude` is installed
  too, unless `.git/sync-local-files` shows it was there at the last run and neither the pull nor an
  uncommitted checkout copy changed it: the file sync deletes a file on both machines before the
  commit that deletes it reaches the other checkout, and the run names the first five it leaves
  out and counts the rest. It then scans everything that would be published for the local user
  name, home paths, the git identity, email addresses and credential-shaped strings, exits non-zero
  on a hit, and prints `git status`. Literals listed one per line in `sync-allow.txt`, when that
  file exists, are exempt. Literals listed one per line in
  the git-ignored `sync-deny.txt` fail the scan in any case, and `sync.sh --check-message`, run from
  the untracked commit-msg hook of the checkout and of each mirror, holds commit messages to the
  same list, less the literals that `sync-deny-skip.txt` in that repository's git directory lists,
  such as an employer's name in a repository the employer owns.
- A file sync that shares `~/.claude` between two computers brings a mirrored file over from the
  one that committed it before the pull here, a run copies it into the checkout, and git then
  refuses the pull over that copy. `sync.sh` gets past that by itself: when every file in the
  pull's way is a mirrored file whose checkout copy holds the same bytes as its `~/.claude` copy,
  it puts those copies back to HEAD, fast-forwards and reconciles. A checkout copy that differs
  from a `~/.claude` copy changed since HEAD, such as one an earlier run copied in before the file
  sync brought a newer file, first gets the `~/.claude` copy, as the reconcile would give it
  anyway, so the pull runs in that same run. A file whose `~/.claude` copy is the pulled version
  ends clean, and one that holds more, such as another session's uncommitted hunk, gets that back
  as a local change: a copy that removes no line the pull wrote and adds back none it removed holds
  the pulled change, and is never called changed on both sides. A copy that lacks the pulled change
  still stops the run, as does a pull refused for any other reason, such as a change to a file that
  is not mirrored, a change made only in the checkout copy or a commit made here that the remote
  lacks. No `~/.claude` copy is overwritten on the way.
- `hooks/mirror-sync.sh` runs a plain `sync.sh` in the background at the start of every prompt of
  every session, so the pull and the reconcile need no run of their own. It commits and pushes
  nothing: local changes wait in the checkout for the session that made them. What stops a run, such
  as a pull that would overwrite a change to a file that is not mirrored, reaches each session once
  as context at its next prompt, and the reply names it. Runs take `.git/sync.lock`, and one waits
  for another.
- A file under `~/.claude` that names a project, client or person can still reach the mirrors:
  `sync-private.txt`, beside `sync.sh` and ignored by git, lists such files one per line, and
  `sync.sh` copies each from `~/.claude` into every mirror, never into the checkout, scanning it
  for credentials alone. Named after `--commit`, they are committed in the mirrors only, and a run
  that names no other changed path commits nothing in the checkout. The mirrors' commit-msg hook
  still checks the deny list, so the message names such a file by what it does. A file that no
  copy may hold, such as one with a contract's figures, stays off the list. Which files the list
  names lives in the checkout's project memory, and each of them ends by saying it is mirrored.
