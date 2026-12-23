# Power-off once the work is done

The user, 2026-11-25: "well this is just dissapointing. you were supposed to poweroff. now im home
already. fix for future". The prompt at 06:53 had asked for a power-off once the work was done; at
07:06 a command that rewrote a commit stopped for the user's approval, and the session waited on it
until the user approved it at 15:30, home again, with the desktop still on.

- At a prompt that asks for a power-off once the work is done, the turn's first tool call starts
  `systemd-run --user --unit=claude-poweroff --collect
  ~/.claude/skills/cachyos/poweroff-when-idle.sh <minutes>` outside the sandbox, which blocks the
  user bus. It turns off at once every Hue light the bridge reports on and reachable, the strip and
  the bedroom ceiling light alike, and has `~/.claude/skills/gn/gn.sh wait` cover every screen in
  black and turn the RAM lights off, then powers off once every Claude Code session on this desktop,
  the one that started it included, has ended its turn and its background work, and logs each
  light and each session it waits for to the user journal under that unit, and the screens and RAM
  lights under gn-wait. Input lifts the black, which is back after 5 minutes without any. The user,
  2026-12-23: "poweroff (this should also already put lights off like gn) and shut down computer
  after all chats are done", then "oi poweroff means black monitors too", said when the lamp alone
  had gone off. The user, 2026-12-22:
  "yeah no im not too sure if you waited enough when i said poweroff for the sessions. also when i
  say poweroff you can already shut down lights as you wait for the sessions to end their turns",
  then "both if either is on", the answer to whether poweroff turns off only the strip or the
  bedroom ceiling light too. Claude's reading: a light the bridge reports on but unreachable, such
  as one switched off at the wall, gets nothing, since the bridge cannot reach it. The unit runs
  outside the session, so a permission prompt, a usage limit or a hung command cannot keep the
  machine on past the minutes, which cap the wait: the time the work should take plus a margin, 60
  when the prompt names no time. A session busy with no change for 15 minutes, such as one held by
  an approval prompt, counts as stopped. When `systemctl --user is-active claude-poweroff` says it
  runs already, as after poweroff in another session, the session leaves it. A session still working
  as the cap nears runs `systemctl --user stop claude-poweroff` and starts the unit again with more
  minutes.
- The word poweroff asks for this, alone or beside other words, in a prompt or in a message sent
  mid-turn: the user, 2026-11-29: "poweroff means poweroff when youre done with your turn.
  poweroff", sent while a session was still working on another task. Claude's reading: the session
  finishes that turn's work, then powers off as below, without asking.
- Once poweroff is asked, the session runs no step that can stop for the user's approval in its
  permission mode, such as creating or publishing a repository, a push to a new remote, a rewrite
  of a pushed commit, a force push, a `git config` change, an edit outside the project or a browser
  step. It finishes the rest, powers off, and its closing reply names each step it left for the
  next prompt. The user, 2026-11-30: "bro you again stoped to ask something when i said poweroff",
  after a session went on past "poweroff" to a `git config` change and `gh repo create --public`.
- Poweroff also archives the session: the user, 2026-12-16: "and from here on out archive this
  session if i say poweroff". Once `handoff.md` holds what a later session needs for any work this
  one leaves open, as the archive rule in `~/.claude/CLAUDE.md` says, the session archives itself:
  the unit started at the first call runs outside the session, which archiving stops, and counts
  this session done once its process ends. Its last message holds the closing reply and then its
  last call, `archive_session` with `self`, since the conversation ends at that call's result. A
  wrap-up call, when the turn has one, comes before the archive, so its question shows: the user,
  2026-12-02: "why no ctrl enter question prompt?", after a session put its question in the
  next-step box, then started the power-off, and the box showed no question.
- Claude's reading: a prompt saying the user is back at the machine ends the ask, so the session
  runs `~/.claude/skills/cachyos/poweroff-when-idle.sh back` outside the sandbox, which stops the
  unit, brings back the screens and the RAM lights, turns on each light the unit turned off, and
  powers nothing off.
- A reboot waits the same way, with `reboot` after the minutes, and leaves the lights and the
  screens as they are.
  For a suspend, the session arms `~/.claude/skills/cachyos/poweroff-after.sh <minutes> suspend`
  with the Bash tool's `run_in_background`.
- What holds a shutdown here, read from Plasma 6.8.2's KWin and the Claude app's code on
  2026-12-06: Plasma's Shut Down closes every window first, and KWin lists the apps that did not
  close and logs out anyway after 2 minutes, or at once on its Log Out Anyway button. The Claude
  app refuses its own quit while a session counts as working, and a session with Remote Control on
  counts as working while it waits on an approval prompt. `systemctl poweroff`, which
  `poweroff-after.sh` runs, closes no windows, and systemd ends the app 10 s after its stop signal.
  A reply about a shutdown that waits on an app gives that 2-minute limit, never calls it a hang.
