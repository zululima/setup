---
name: gn
description: Good night on the Linux desktop: Hue lights and RAM lights off, every screen black, and the machine powered off once every Claude Code session there is done, and the same dark, with no power-off, at daydream and while the user's phone is out. Load when the user types gn, good night or daydream, says they go to sleep, asks to turn that desktop off once the work is done, says they are up or back while gn runs, or says the screens or lights are dark while they are home.
---

# Good night

The user, 2026-12-22: "okay another command for you gn which means turn off lights, screens black
(so that chrome etc can work) and ram lights off too. actually you can put the rgb lights back on
when im done sleeping irl", then "do the gn when youre done. im heading to sleep and i want lights
off" [2026-12-23], then "also remove the poweroff prompt. replace with gn. gn should also still put
all lights off and screens black but only when the session are done with theri turns, not just with
conventient pause break, the machien shoudl poweroff. dreamihng is ofc usually something which turn
dont end" [2026-12-26].

- At gn, the session's first tool call on the desktop is `~/.claude/skills/gn/gn.sh start`, outside
  the sandbox, which blocks the user bus. It asks nothing first. Then `gn.sh status` shows that the
  unit is active, what it switched and which sessions it waits for, and the reply names each light
  that did not go off.
- gn darkens everything at once and powers off last. The machine goes off once `sessions-at-work.sh`
  and `downloads-at-work.sh` beside this file have listed nothing, and nobody has touched the
  desktop, for 10 minutes on end. It waits for the downloads in Firefox too: "that also includes
  waiting for the firefox donwloads to finish" [2026-12-28]. One that has written nothing for 15
  minutes counts as stalled, which is Claude's own choice. A session counts as at work while its
  turn runs, while a background job of its own runs or waits after the turn, and a dream run also
  while it waits for its 5-hour limit to reset. There is no time limit, so a dream keeps the machine
  on until it ends. A turn that an approval prompt or a usage limit has held for 15 minutes counts
  as done, since nobody is up to answer. The 10 and 15 minutes are Claude's own choice.
- Until then sessions, downloads and Chrome go on under the black screens. Work the same prompt asks
  for goes on after that first call. The power-off waits for sessions and Firefox downloads alone,
  so a reply names a download in another program or another job outside them that it would cut, when
  the session knows of one.
- `daydream`, a command the user types in a terminal, is gn without the power-off: "daydream command
  from terminal should turn off lights and screens like gn does but not shut down computer"
  [2026-12-30]. It runs `gn.sh daydream` and ends as a gn typed at that hour does. It takes the
  place of a gn that runs, and a later gn takes its place. Typed to Claude Code, the session runs
  `gn.sh daydream` outside the sandbox and goes on with its work, with no archive.
- The word poweroff has no meaning of its own any more. A prompt that asks for this machine to go
  off once the work is done, in whatever words, gets gn. A reboot or a suspend is in `reboot.md` of
  the `cachyos` skill.
- Once gn is typed, the session finishes its work and runs no step that can stop for the user's
  approval in its permission mode, such as creating or publishing a repository, a push to a new
  remote, a rewrite of a pushed commit, a force push, a `git config` change, an edit outside the
  project or a browser step. Its closing reply names each step it left for the next prompt. It also
  ends each background job of its own that nothing needs any more, such as a dev server, since one
  that never ends keeps the machine on all night. The user, 2026-11-30: "bro you again stoped to ask
  something when i said poweroff", the word gn replaced.
- gn also archives the session it was typed in, as poweroff did: "and from here on out archive this
  session if i say poweroff" [2026-12-16]. Once `handoff.md` holds what a later session needs for
  any work this one leaves open, the session's last message holds the closing reply and then its
  last call, `archive_session` with `self`, since the conversation ends at that call's result. A
  wrap-up call, when the turn has one, comes before the archive, so its question shows. The unit gn
  runs outside the session, so it goes on.
- The night ends by itself, with no power-off, as the head of `gn.sh` says: the first key press or
  mouse move from 05:00 on, or a gm, wake up, good morning or huomenta typed to Claude Code on
  either computer. Input before 05:00 lifts the black for as long as it is used and 5 minutes more,
  with the lights left off, and starts the 10 quiet minutes again. The 05:00 is Claude's own choice,
  from the user's typed prompts of the five weeks before 2026-12-23, which show none between 00:00
  and 05:00 on other nights and the earliest at 05:36. A gn typed between 05:00 and 20:00, such as
  on the way to work, ends the same way at the first input from 10 minutes after it.
- When the user says on the desktop that they are up or back and the lights are still off, or takes
  a gn back, the session runs `gn.sh back` outside the sandbox, which also calls the power-off off.
- While a night runs, no session opens or raises a window to show the user something, and none turns
  a light on.
- gn typed on another computer than the desktop goes there as a prompt file whose text is gn, as
  `~/.claude/on-demand/other-machine.md` says for the desktop, and the reply says so.
- The same black comes by itself while the user is out: "rgb lights can also turn off when i leave
  the wifi along with the lights. the screens also should go dark/black but so that claude can keep
  working when i leave wifi" [2026-12-23]. The program that watches for the phone runs
  `gn.sh away` at the departure, and the phone's return brings the RAM lights and the screens back.
  Input lifts the black until 15 minutes pass without any. It never powers off. When the user is
  home and it is dark all the same, the session runs `gn.sh back` outside the sandbox and reads the
  watcher's log.
- Under any of these blacks a session works as ever: a screenshot, and a remote desktop, shows the desktop
  without the cover.
- White lights stay off in the morning, since the user asked for the RGB lights back. After a
  power-off, the strip comes on with the machine, through the user's own boot step, and the RAM
  sticks show their own effect until gn next switches them.
- A program that turns the Hue lights on by itself, such as one that watches for the phone, first
  reads `$XDG_RUNTIME_DIR/gn-until` and leaves them off while that time, in epoch seconds, lies
  ahead.
