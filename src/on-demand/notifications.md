---
trigger: tool :: ^PushNotification$ :: . :: context
trigger: tool :: ^Bash$ :: display notification|terminal-notifier|notify-send|kdialog --passivepopup :: block
---

# Notifications

- A `PushNotification` goes out only while the screen is locked or off, or while the user has left
  the computer on, as their phone gone from the home Wi-Fi shows on the Linux desktop. A session
  that no window shows says nothing about whether the user is away, since they may be in another
  session, and while the screen is on and unlocked with the user at it the reply and the sidebar
  reach them.
- A desktop notification a session sets up or sends, a test one too, brings the app it is about to
  the front when clicked, such as the terminal a command ran in. On macOS, `osascript`'s `display
  notification` does not: macOS shows it as Script Editor's, and a click opens Script Editor's Open
  dialog over the user's work.
