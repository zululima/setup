---
trigger: tool :: ^PushNotification$ :: . :: context
trigger: tool :: ^Bash$ :: display notification|terminal-notifier|notify-send|kdialog --passivepopup :: block
---

# Notifications

- A `PushNotification` goes out only once the user has left every machine: "when macbook and desktop
  im clearly afk from send me notification when session needs my input" [2026-12-23]. A machine
  counts as left while its screen is locked or off, or while the user has left it on, as their phone
  gone from the home Wi-Fi shows on the Linux desktop. A session that no window shows says nothing
  about whether the user is away, since they may be in another session, and at either machine the
  reply and the sidebar reach them.
- The `away-push` mod sends the question a turn ends on by itself, at once or when the user leaves
  within 15 minutes, so a session sends no push of its own for that question. It leaves out a
  question about archiving and a turn that ends with no question.
- A test push goes out alone, under a word no other push holds, and the question about it is a yes
  or no on that word: "how should i know" [2026-12-23], said after a session sent two test pushes
  and asked which of them had reached the phone by their times. Claude's reading: the session also
  has it come a few minutes after the reply that announces it, from a session the user does not have
  open, so the phone can be locked by then.
- A desktop notification a session sets up or sends, a test one too, brings the app it is about to
  the front when clicked, such as the terminal a command ran in. On macOS, `osascript`'s `display
  notification` does not: macOS shows it as Script Editor's, and a click opens Script Editor's Open
  dialog over the user's work.
