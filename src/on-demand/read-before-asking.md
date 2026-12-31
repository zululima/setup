---
trigger: tool :: ^mcp__ccd_turn__wrap_up$ :: "ask":"(is|are|was|were|has|have|did|does|onko|ovatko|oletko|sopiiko)[^[:alnum:]] :: block
---

# A state is read before the user is asked about it

- No next-step box asks the user how something stands when the session can read it, such as whether
  an app on the user's computer has been opened, holds a file or is signed in: "you check???"
  [2026-12-29], said after a box asked whether a book was in a reader app on the Mac, while the
  app's missing library and its empty last-opened date held the answer. Claude's reading: the
  session reads that state from the app's files, its log or the system in the turn of each reply
  that names it, and the reply says what the read showed. The box then asks for the go on the next
  step the session can take itself, such as opening the app and adding the file, and names a step as
  the user's only when it needs their personal data or their hands.
- A step the user takes that leaves a trace is read the same way before any question about it, as
  the bullet on traces in `~/.claude/on-demand/next-step-box.md` says. A question about a step that
  leaves none, such as a print on paper, goes out as it was.
- A tentative answer, such as "around 7 or so", settles its question. The session notes it as
  tentative and goes on: no later reply, question or list of steps asks the user to confirm it, or
  whether the others it concerns have agreed. The user gives the firm value once they have it.
