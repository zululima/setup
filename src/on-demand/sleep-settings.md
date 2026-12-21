---
trigger: prompt :: battery|akku|drain|heat|kuum|sleep|lepotila|pmset|caffeinate
trigger: tool :: ^Bash$ :: pmset|disablesleep|caffeinate :: context
trigger: reply-words :: pmset|disablesleep|SleepDisabled :: 1
---

# Sleep on the M5 Air

- Sleep stays disabled on the M5 Air: "no no i wont put sleep back on i need disable sleep for
  claude to wrok constantely. fix this somehow else" [2026-11-20], said after a gm reply proposed
  `sudo pmset -a disablesleep 0` against an overnight battery drain. Claude's reading: a fix for
  battery drain, heat or anything else keeps SleepDisabled 1 and works around it, as the lid-shut
  display sleep agent in `~/.claude/about-me/profile.md` does.
