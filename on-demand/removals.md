---
trigger: tool :: ^Bash$ :: (^|[^[:alnum:]_.-])rm[[:space:]]([^;&|'\\]|\\[^n])*[$`]|sh[[:space:]]+-[[:alpha:]]*c[[:space:]].*[^[:alnum:]_.-]rm[[:space:]] :: block
trigger: tool :: ^Bash$ :: (^|[^[:alnum:]_.-])rm[[:space:]] :: context
---

# Removals

- A removal a session runs names each target as a literal path, never through a shell variable, and
  stands in the Bash command itself, never in a `bash -c` or `zsh -c` string. Claude Code's built-in
  removal check refuses a target it cannot resolve, such as `"$D"/*.tmp`, and a `-c` script it
  cannot read, before any part of the command runs, and no allow rule or auto mode lets it through.
