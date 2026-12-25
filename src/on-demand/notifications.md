---
trigger: tool :: ^PushNotification$ :: . :: context
trigger: tool :: ^Bash$ :: display notification|terminal-notifier|notify-send|kdialog --passivepopup :: block
---

# Notifications

- A `PushNotification` goes out only once the user has left every machine: "when macbook and desktop
  im clearly afk from send me notification when session needs my input" [2026-12-23]. A machine
  counts as left while its screen is locked or off, or while the user has left it on, as their phone
  gone from the home Wi-Fi shows on the Linux desktop and 20 minutes without a touch show on an open
  Mac, the `left` line of `~/.claude/lid-sleep/black-screens`. A shorter pause is no sign of it:
  "claude still shows notifications to my iphoen although im clearly on the keybaord at mac"
  [2026-12-25], said after 5 untouched minutes had counted. A session that no window shows says
  nothing about whether the user is away, since they may be in another session, and at either
  machine the reply and the sidebar reach them.
- The `away-push` mod has the session send the question a turn ends on: while the user is away it
  tells the session to call `PushNotification` before its closing message, and a turn that ended on
  a question without one, or that the user left within 25 minutes, gets one more prompt that asks
  for the push. A session sends that push only when the mod's words say so. The mod leaves out a
  question about archiving and a turn that ends with no question.
- `"pushSent":true` in the tool's answer does not show that a push reached the phone: one that a
  mod sends itself, through `$.tool.call`, gets that answer and never arrives, while one that
  Claude sends does. Only the user can say that a push arrived.
- A mod is tried out from its working copy, in a headless session with `claude -p --plugin-dir
  <copy>`, never from its folder under `~/.claude/mods`: every new session loads that folder, open
  ones reload it on each save and Syncthing carries it to the other machine. Only a version whose
  tests and dry runs passed goes there.
- A test push goes out alone, under a word no other push holds, and the question about it is a yes
  or no on that word: "how should i know" [2026-12-23], said after a session sent two test pushes
  and asked which of them had reached the phone by their times. Claude's reading: the session also
  has it come a few minutes after the reply that announces it, from a session the user does not have
  open, so the phone can be locked by then.
- A desktop notification a session sets up or sends, a test one too, brings the app it is about to
  the front when clicked, such as the terminal a command ran in. On macOS, `osascript`'s `display
  notification` does not: macOS shows it as Script Editor's, and a click opens Script Editor's Open
  dialog over the user's work.
