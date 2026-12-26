# Reboot or suspend once the work is done

A power-off once the work is done is gn, as the `gn` skill says. The user, 2026-12-26: "also remove
the poweroff prompt. replace with gn."

- At a prompt that asks for a reboot once the work is done, the turn's first tool call starts
  `systemd-run --user --unit=claude-reboot --collect
  ~/.claude/skills/cachyos/reboot-when-idle.sh <minutes>` outside the sandbox, which blocks the
  user bus. It reboots once `~/.claude/skills/gn/sessions-at-work.sh` lists no Claude Code session
  on this desktop, the one that started it included, and logs each session it waits for to the user
  journal under that unit. The lights and the screens stay as they are. The unit runs outside the
  session, so a permission prompt, a usage limit or a hung command cannot hold the reboot past the
  minutes, which cap the wait: the time the work should take plus a margin, 60 when the prompt names
  no time. When `systemctl --user is-active claude-reboot` says it runs already, the session leaves
  it. A session still working as the cap nears runs `systemctl --user stop claude-reboot` and starts
  the unit again with more minutes. A prompt saying the user is back ends the ask, so the session
  stops the unit.
- For a suspend, the session arms `~/.claude/skills/cachyos/poweroff-after.sh <minutes> suspend`
  with the Bash tool's `run_in_background`.
- Until the reboot or suspend, the session runs no step that can stop for the user's approval, as
  the `gn` skill says for the night.
- What holds a shutdown here, read from Plasma 6.8.2's KWin and the Claude app's code on
  2026-12-06: Plasma's Shut Down closes every window first, and KWin lists the apps that did not
  close and logs out anyway after 2 minutes, or at once on its Log Out Anyway button. The Claude
  app refuses its own quit while a session counts as working, and a session with Remote Control on
  counts as working while it waits on an approval prompt. `systemctl poweroff`, which
  `poweroff-after.sh` runs, closes no windows, and systemd ends the app 10 s after its stop signal.
  A reply about a shutdown that waits on an app gives that 2-minute limit, never calls it a hang.
