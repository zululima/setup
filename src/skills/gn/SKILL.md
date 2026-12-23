---
name: gn
description: Good night on the Linux desktop: Hue lights and RAM lights off, every screen black but still powered, and the RGB lights back on when the user is up, and the same dark while the user's phone is out. Load when the user types gn or good night, says they go to sleep, says they are up while gn runs, or says the screens or lights are dark while they are home.
---

# Good night

The user, 2026-12-22: "okay another command for you gn which means turn off lights, screens black
(so that chrome etc can work) and ram lights off too. actually you can put the rgb lights back on
when im done sleeping irl", then "do the gn when youre done. im heading to sleep and i want lights
off" [2026-12-23].

- At gn, the session's first tool call on the desktop is `~/.claude/skills/gn/gn.sh start`, outside
  the sandbox, which blocks the user bus. It asks nothing first. Then `gn.sh status` shows that the
  unit is active and what it switched, and the reply names each light that did not go off.
- gn stops no work: sessions, downloads and Chrome go on under the black screens. Work the same
  prompt asks for goes on after that first call. With the word poweroff in the prompt, the power-off
  of the `cachyos` skill runs in place of gn, since it turns the same lights off and runs
  `gn.sh wait` for the same black until the machine is off.
- The night ends by itself, as the head of `gn.sh` says: the first key press or mouse move from
  05:00 on, or a gm, wake up, good morning or huomenta typed to Claude Code on either computer.
  Input before 05:00 lifts the black for as long as it is used and 5 minutes more, with the lights
  left off. The 05:00 is Claude's own choice, from the user's typed prompts of the five weeks before
  2026-12-23, which show none between 00:00 and 05:00 on other nights and the earliest at 05:36.
- When the user says on the desktop that they are up and the lights are still off, or takes a gn
  back, the session runs `gn.sh back` outside the sandbox.
- While a night runs, no session opens or raises a window to show the user something, and none turns
  a light on.
- gn typed on another computer than the desktop goes there as a prompt file whose text is gn, as
  `~/.claude/on-demand/other-machine.md` says for the desktop, and the reply says so.
- The same black comes by itself while the user is out: "rgb lights can also turn off when i leave
  the wifi along with the lights. the screens also should go dark/black but so that claude can keep
  working when i leave wifi" [2026-12-23]. The program that watches for the phone runs
  `gn.sh away` at the departure, and the phone's return brings the RAM lights and the screens back.
  Input lifts the black until 15 minutes pass without any. When the user is home and it is dark all
  the same, the session runs `gn.sh back` outside the sandbox and reads the watcher's log.
- Under any of these blacks a session works as ever: a screenshot, and a remote desktop, shows the desktop
  without the cover.
- White lights stay off in the morning, since the user asked for the RGB lights back.
- A program that turns the Hue lights on by itself, such as one that watches for the phone, first
  reads `$XDG_RUNTIME_DIR/gn-until` and leaves them off while that time, in epoch seconds, lies
  ahead.
