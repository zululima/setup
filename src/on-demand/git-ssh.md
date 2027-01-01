---
trigger: tool :: ^Bash$ :: "dangerouslyDisableSandbox":true :: skip
trigger: tool :: ^Bash$ :: "command":"git[[:space:]]+[a-z](2>&1|[^|;&])*((&&|;)[[:space:]]*git[[:space:]]+[a-z](2>&1|[^|;&])*)*[^\\]"[,}] :: skip
trigger: tool :: ^Bash$ :: ("command":"|&&|[;|(]|\\n)[[:space:]]*git[[:space:]]+(-C[[:space:]]+(\\"[^"]*"|[^[:space:]"]+)[[:space:]]+)?(fetch|pull|push|commit|rebase|cherry-pick|revert)([^[:alnum:]_-]|$) :: block
---

# Git in the sandbox

- In the Bash sandbox a fetch, pull or push over SSH fails with `Permission denied (publickey)` and
  a signed commit with `No private key found`. The `git *` exception in `settings.json` holds only
  when every command in the call is a plain git one, with no `-C`, `cd` or pipe: one `echo` or
  `date` among them puts the whole call in the sandbox too. So in the shell's own checkout these
  run with plain git commands alone, as in `git fetch --all --prune && git status -sb`. A label
  comes from `git log -1 --format='fast-forward %h'`, the time from a call of its own.
- What reads remote refs after a fetch follows it by `&&`, with no pipe on the fetch, so it never
  runs on the old refs a failed fetch leaves.
