---
trigger: tool :: ^Bash$ :: git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+(switch|checkout|worktree|submodule)([[:space:]"]|$)|gh[[:space:]]+pr[[:space:]]+checkout :: context
trigger: prompt :: submodule|alimoduuli|(switch|change|check ?out|vaihda)[^.?!]{0,30}(branch|haara)|gh pr checkout|git (switch|checkout)
---

# Submodules after a branch switch

- After every branch switch in a repository with submodules, run `git submodule update --init`.
  The switch moves each submodule's pin in the index but leaves its work tree where it was, so a
  stack that bind-mounts the submodule keeps running the old code, and a cache built by the
  previous pin can fail in ways nothing logs. Run the update every time, without checking first
  whether the pin moved. `gh pr checkout` is a switch too and leaves submodules alone unless
  given `--recurse-submodules`. This holds for switches run and for switch commands given to the
  user.
