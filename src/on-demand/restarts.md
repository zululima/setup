---
trigger: tool :: ^mcp__ccd_turn__wrap_up$ :: restart|reboot|shut ?down|log ?out|uudelleenk|sammut :: block
trigger: prompt :: restart|reboot|shut ?down|log ?out|uudelleenk|sammuta|sammutus
trigger: tool :: ^Bash$ :: nmcli[^|;&]*[[:space:]](up|down|reapply|connect|disconnect|off)([^[:alnum:]_-]|$)|systemctl[^|;&]*[[:space:]](restart|stop)[[:space:]]+(NetworkManager|systemd-networkd|systemd-resolved) :: block
trigger: tool :: ^mcp__claude-in-chrome__ :: action_summary":"[^"]*(reboot|restart) :: block
---

# Restarts while sessions are in progress

- A session suggests a restart of a machine only when no other Claude Code session on that machine
  is in progress: "next time suggest restart when no sessions are in progress" [2026-12-17], said
  after a reply's next-step box asked whether to restart the Mac for a login test while the gm
  session was working. In the turn of the suggestion, before it, the session reads
  `list_sessions` and counts each row whose `state` is `working` or whose `isRunning` is true,
  background work included. On Linux it also runs `~/.claude/skills/gn/sessions-at-work.sh`
  outside the sandbox, in every turn that reads `list_sessions` for a restart, and counts each to-do
  session it prints, since those run in tmux and `list_sessions` leaves them out. When one is in
  progress, the reply names each, with its link when it has one, says what the restart would settle
  or fix and that it waits for them, and asks nothing about a restart, in its text or its next-step
  box, nor whether those sessions have finished, which the two show. In that turn the session starts
  `~/.claude/hooks/sessions-idle-wait.sh` in the background, with their `local_` ids, or with none
  when only a to-do session is at work, since the wait covers those by itself. The run is named as
  `~/.claude/on-demand/background-runs.md` says, and the turn ends on it. The turn that the wait's
  end starts reads both again: one that finds none in progress asks about the restart then, and one
  that finds some starts the wait again for them. When a restart the user makes anyway, such as the
  one the `gm` skill runs, settles the same thing, the reply says so in place of the ask.
- Claude's reading: a shutdown, a logout and a quit of the Claude app end running sessions as a
  restart does, so a suggestion of one takes the same check. A session that waits for the user,
  `needs_input`, or is idle, is not in progress.
- A step of the session's own that cuts the internet of this machine, such as a restart of the
  router or a new network address, waits for the other sessions the same way, also when the user has
  said go to it. The cut breaks off a reply another session is writing, and a reply that has just
  ended gets no next-step box, since the app asks for its buttons over the internet and gives up
  after 10 seconds. Right before the step the session reads `list_sessions`, waits with
  `~/.claude/hooks/sessions-idle-wait.sh` for each other session in progress, and takes the step
  once none has been for 10 seconds. A user who wants it at once gets it at once, so the reply that
  names the wait asks that in its next-step box, as in "Shall I update the router now, without
  waiting for the other sessions?". Only a machine whose own internet the step cuts has sessions to
  wait for: the session checks that machine's network with `netstat -rn` first.
