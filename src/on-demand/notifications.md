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
- The `away-push` mod has one push sent for all the questions that wait: "cant tell so many
  notifications from you" [2026-12-25], said after a reply asked which push they had seen, on a day
  after 81 had gone out, then "yes" [2026-12-25] to one notification for all waiting questions, 5
  minutes after they last typed. A session whose turn ends on a question notes it in
  `~/Misc/.claude-away-push`, which Syncthing carries between the machines. Once the user is away,
  and for 5 minutes has typed to no session and been at no machine, the session that asked last gets
  a prompt that asks for the push. After it none goes out until the user types or is at a machine
  again, unless work mode is on: "yes but maybe i should enter some work mode for all of this
  somehow?" [2026-12-30], the answer to whether new questions should push too while they are out,
  then "Yes, set it up" [2026-12-30] to the iPhone's Work Focus as that mode. While the file
  `work-mode` in that folder holds `on`, questions that come after a push get one more, at least 10
  minutes after the last, with all that wait named in it. shot-relay on the Mac copies that word
  from `state/work-mode.txt` in iCloud Drive > Shortcuts, which the iPhone's shortcuts work-mode-on
  and work-mode-off write when the Work Focus turns on and off. On 2026-12-31, with the phone
  unlocked, "on" reached the Mac in 6 seconds and "off" in 15; with the phone locked neither has
  run yet. A session sends that push only when the mod's words say so. Claude's reading: it sends
  none of its own accord for a question that waits, and a push the user asked for, such as at the
  end of a lid test, still goes out by itself. The mod leaves out a question about archiving and a
  turn that ends with no question.
- The turn that sends the mod's push ends on two short lines, that the question went to the user's
  phone and the question itself, never on the closing message again: "you keep calling some tools
  then you output the same message twice" [2027-01-01], said after the mod's words had asked for
  that message again word for word. Claude's reading: the message still stands right above, so this
  turn is an exception to the rules of `~/.claude/CLAUDE.md` that each reply is complete without the
  earlier ones and gives every step still to do again.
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
- A test push whose result hangs on something the user wears or does, such as AirPods in their ears,
  goes out only once they say in the session that it is so, never on a sign such as both machines
  being left: "i wasnt probably on my airpods idk why you assumed im all day on my airpods"
  [2026-12-30], said after a session sent a push for Siri to read aloud the moment both machines
  counted as left. Claude's reading: they say so when it suits them, such as from the Claude app on
  the phone, and the push comes a minute later. Nor does a way to reach the user rest on AirPods
  alone: the plan for it also says what happens with none in, such as a push on the lock screen or
  the watch.
- A desktop notification a session sets up or sends, a test one too, brings the app it is about to
  the front when clicked, such as the terminal a command ran in. On macOS, `osascript`'s `display
  notification` does not: macOS shows it as Script Editor's, and a click opens Script Editor's Open
  dialog over the user's work.
