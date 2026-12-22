---
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: \.claude/projects/[^/]+/memory/ :: block-shared
trigger: tool :: ^Bash$ :: (>|tee |sed -i|perl -i|cp |mv )[^|;&]*\.claude/projects/[^/]+/memory/ :: block-shared
trigger: prompt :: share-memories|shared-memories|share: no
---

# Memory notes shared with colleagues

- The `PostToolUse` hook `~/.claude/hooks/share-memories.sh` shares project memory with
  colleagues on its own. In a repository whose `origin` is under an owner the untracked
  `~/.claude/shared-memories.conf` lists, it copies every note of that project's memory into
  `<repository>/<handle>/` of the shared clone the file names, with `~` for the home directory,
  and commits and pushes. A note that holds a secret, a personal detail or a fact about only the
  user's own machine or habits gets `share: no` in its frontmatter when it is written. So does a
  note that describes a client's or a subcontractor's material, such as what their code does, a
  request sent to them, a non-public address of theirs or a design file key, since a client contract
  may keep that to the people whose work on the project needs it. The hook leaves out a note that
  looks like it holds a password or token and names it, and the answer is to move the secret out or
  add `share: no`, never to reword it past the check.
