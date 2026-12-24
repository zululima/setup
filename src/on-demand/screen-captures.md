---
trigger: tool :: ^Bash$ :: (^|\\n|[^[:alnum:]_.-])(screencapture|spectacle|grim)[[:space:]] :: block
---

# Pictures of the screen

- A session that photographs the user's screen for a check of its own takes only the part that shows
  its own work: one window with `screencapture -x -o -l <window id>`, or the menu bar's strip alone
  with `-R`, whose last figure is the bar's height. A larger region or the whole screen takes in
  whatever the user has open, such as a chat with someone, and what a session reads of a picture
  stays in its transcript also after the file is deleted. When the check needs more than that, such
  as the look for leftovers on screen before the question whether to archive, the session lists the
  windows with `~/.claude/hooks/windows.sh` first and photographs only those its own work opened.
- A picture that caught something of the user's all the same is deleted in the same turn, and the
  reply says what kind of thing it caught, without its words, and that the transcript still holds
  it.
