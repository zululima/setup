---
trigger: tool :: ^Bash$ :: missing-box-check :: context
trigger: prompt :: (ios|iphone|phone|remote|another device).*(ctrl|cmd)[ +-]?enter|(ctrl|cmd)[ +-]?enter.*(ios|iphone|phone|remote|another device)
---

# A next-step box that Remote Control leaves out

- A reply to a prompt that came from another device over Remote Control gets no box on any device.
  The app on the host, claude-desktop 19.39161.7 as read from its `app.asar`, skips the side
  question while Remote Control is on for the session and its latest prompt came from another
  device. No setting opens that gate, and in a session started in the host's own app a prompt typed
  there opens it again. The transcript row of a prompt from another device carries
  `queueSkipSlashCommands`, and the session's record `local_<id>.json` among the app's session
  records then holds `steeredByRemoteClient`. When the check names this gate, the reply says that a
  prompt typed on the host brings the box back. Another computer's desktop app can draw the box the
  host did build, and a button pressed there is itself a prompt from another device, so over Remote
  Control the buttons work at most once after each prompt typed on the host. That is Claude's
  inference from six answers, and a comment of the open issue
  [https://github.com/anthropics/claude-code/issues/106279](https://github.com/anthropics/claude-code/issues/106279)
  reports the box on a second Windows computer. On 2026-12-22 a question to archive the session, in
  the wording `~/.claude/on-demand/next-step-box.md` gives, showed no button on the other device all
  the same, with two reply buttons in the host's record, and the cause is open. No hook or wording
  rule changes for a miss on another device before the host's `answerBox.actions` is read. The phone
  apps never show the box, as the issue's other comments report. When the user says the box is
  missing on a remote session, the reply covers each device without asking which it was, and files
  no new issue for any.

- A session started from another device, such as the phone, or by a program over Remote Control gets
  no box at all, a prompt typed on the host included. The app settles at a session's first start
  whether it may have one, keeps that in `promptAppendSnapshot.toolSets` of its record, and leaves
  it out for every session whose record holds `remoteControlSpawn`, as the code of claude-desktop
  20.12914.0 shows and two such sessions of 2027-01-01 did, one with two prompts typed on the host.
  What gets a new session with the box from the phone is a session opened by hand in the host's app:
  a prompt sent to it from the phone has it call `start_session`, and the new session has the
  `wrap_up` tool, which draws the box. Two sessions started so on 2026-12-29 and 2026-12-30 had it,
  and its buttons were pressed on the host in the second, the first one before any prompt was typed
  there, with claude-desktop 20.10192.1 installed. One started so on 2027-01-01 with 20.12914.0 drew
  the box too, on its first reply. A session started from the phone cannot stand in for the one
  opened by hand, since a session it starts takes over that it has no box, as the next bullet says.

- A session that began outside the app and was moved into it gets no box either, whoever types there:
  one started from the phone or a terminal and moved with `/desktop`, or picked up from the app's own
  list. Its record holds `adoptedFromOtherSurface` and `turnBox: false`. On 2027-01-02 none of the 33
  such records on the CachyOS desktop held a box, while all 397 of the sessions opened in the app
  whose record names the setting had it on, with claude-desktop 20.12914.0 installed. A session
  that one without the box starts with `start_session` takes that over: the one tried that day had
  `turnBox: false` too, while all 41 started by sessions with the box had it on. So a reply that
  moves a session into the app says that its questions there come without a button. To have one, the
  user opens a new session in the app by hand, and the reply gives the words to type there, with the
  work's `handoff.md` written for it. No session without the box starts that one itself.

- The same gate closes with nobody on another device. The app takes a slash command that a mod runs
  through `$.command.run` for a prompt from another device, and a message from a session that counts
  as steered makes the session that gets it count so too. The mark stays until the user types a
  prompt in the host's own app, so with Remote Control on every reply to a background task, a
  subagent or another session until then gets no box. The mod's command is the open issue
  [https://github.com/anthropics/claude-code/issues/119702](https://github.com/anthropics/claude-code/issues/119702),
  the message
  [https://github.com/anthropics/claude-code/issues/105614](https://github.com/anthropics/claude-code/issues/105614).
  The `usage` mod runs `/effort` only when the `ultracode` key of `settings.json` changes under an
  open session, never as one starts; one that runs a command at a session's start or on a timer
  brings the fault back. A message a mod submits with `$.prompt.submit` shuts the gate the same way,
  so the `Notification` hook `~/.claude/hooks/away-push-wake.sh` opens the turn of the `away-push`
  mod as a task's end, and a mod that needs a turn of its own takes that route too. The check names
  the mod and its command or message, and a message from another session as perhaps the cause, since
  only that session's own transcript shows whether it counted as steered.
