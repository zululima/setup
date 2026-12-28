---
trigger: prompt :: battery|akku|drain|heat|kuum|sleep|lepotila|pmset|caffeinate
trigger: prompt :: (save|cut|lower|reduce|less|fewer|burn|eat)[^.?!]{0,30}(usage|tokens?|limits?|costs?|memory|ram|cpu)([^[:alpha:]]|$)|(usage|weekly|5-hour) limit|käyttöraja
trigger: tool :: ^Bash$ :: pmset|disablesleep|caffeinate :: context
trigger: reply-words :: pmset|disablesleep|SleepDisabled :: 1
---

# Sleep, battery and other running costs

- Sleep stays disabled on the M5 Air: "no no i wont put sleep back on i need disable sleep for
  claude to wrok constantely. fix this somehow else" [2026-11-20], said after a gm reply proposed
  `sudo pmset -a disablesleep 0` against an overnight battery drain. Claude's reading: a fix for
  battery drain, heat or anything else keeps SleepDisabled 1 and works around it, as the lid-shut
  display sleep agent in `~/.claude/about-me/profile.md` does.
- Advice on cutting a cost, such as battery drain, never asks the user to run fewer Claude Code
  sessions or to do less in them: the sessions are the user's work. It names a change that keeps
  that work, such as a setting or a fix to something a session left running.
