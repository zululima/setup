---
trigger: tool :: ^mcp__ccd_turn__wrap_up$ :: . :: context
---

# The next-step box

- The box and its buttons are sure to show only while the box's call is the turn's last tool call.
  A tool call after it, such as a read that a `Stop` hook asks for before the turn ends, can leave
  the closing message without them, and the user, who presses Cmd+Enter for the first button, finds
  nothing to press. So a turn that calls any tool after the box's call calls the box again, with the
  same question and buttons, right before its closing message.
- A turn that asks the user anything calls the box with that question, a short answer or a question
  about what a word meant included, since the app draws no buttons for a question in the text
  alone. A question still open from an earlier reply, such as whether to archive the session, goes
  into the box again once the question that held it back is answered.
