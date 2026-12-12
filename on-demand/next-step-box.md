---
trigger: tool :: ^mcp__ccd_turn__wrap_up$ :: . :: context
---

# The next-step box

- The question whether to archive the session reads "Shall I write the handoff and archive this
  session?", with Archive as a reply button first and Not yet second, and no button is the app's
  `archive` action. The app turns that action, or a bare question to archive the session, into a
  control of its own that Cmd+Enter does not press, and the box then shows its question with no
  button to press. On Archive, the session writes its handoff and archives itself with
  `archive_session` and `self`.
- A turn that asks the user anything calls the box with that question, a short answer or a question
  about what a word meant included, since the app draws no buttons for a question in the text
  alone. A question still open from an earlier reply, such as whether to archive the session, goes
  into the box again once the question that held it back is answered.
- A step of the session's that a wait on someone else holds up and that needs the user's go, such
  as a copy that takes the Mac over, is still asked in the box ahead, as in "ready for the copy
  once the watch is in?".
- A button that picks a lettered option is read on its own, so its label never names less than the
  option holds. An option of several items, such as a router, a switch and cables, is named by a
  word that covers all of them, with its total where it fits, as in "a, bundle 127.95 €", never by
  some of its items, which reads as the option without the rest.
