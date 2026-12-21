---
trigger: tool :: ^mcp__ccd_turn__wrap_up$ :: restart|reboot|shut ?down|log ?out|uudelleenk|sammut :: block
trigger: prompt :: restart|reboot|shut ?down|log ?out|uudelleenk|sammuta|sammutus
---

# Restarts while sessions are in progress

- A session suggests a restart of a machine only when no other Claude Code session on that machine
  is in progress: "next time suggest restart when no sessions are in progress" [2026-12-17], said
  after a reply's next-step box asked whether to restart the Mac for a login test while the gm
  session was working. In the turn of the suggestion, before it, the session reads
  `list_sessions` and counts each row whose `state` is `working` or whose `isRunning` is true,
  background work included, and on Linux also each to-do session that `tmux ls` lists. When
  one is in progress, the reply names each with its link, says what the restart would settle or fix
  and that it waits for them, and asks nothing about a restart, in its text or its next-step box,
  nor whether those sessions have finished, which `list_sessions` shows. In that turn the session
  starts `~/.claude/hooks/sessions-idle-wait.sh` with their ids in the background, named as
  `~/.claude/on-demand/background-runs.md` says, and ends the turn on it. The turn that the wait's
  end starts reads `list_sessions` again: one that finds none in progress asks about the restart
  then, and one that finds some starts the wait again for them. When a restart the user makes
  anyway, such as the one the `gm` skill runs, settles the same thing, the reply says so in place of
  the ask.
- Claude's reading: a shutdown, a logout and a quit of the Claude app end running sessions as a
  restart does, so a suggestion of one takes the same check. A session that waits for the user,
  `needs_input`, or is idle, is not in progress.
