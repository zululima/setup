---
trigger: tool :: ^mcp__ccd_turn__wrap_up$ :: "ask":"(is|are|was|were|has|have|did|does|onko|ovatko|oletko|sopiiko)[^[:alnum:]] :: block
trigger: reply :: (^|[[:cntrl:]])[*_]*(is|are|was|were|has|have|did|does|onko|ovatko|oletko|sopiiko)[^[:alnum:]][^[:cntrl:]?]*\?[*_[:space:]]*$
---

# A state is read before the user is asked about it

- What another session of the app shows, such as whether its reply got a button, is read by the
  session that asks, also in a test it gave the user steps for: "also shouldnt you have checked that
  instead of me" [2027-01-01], said after one reply after another ended by asking whether a button
  showed. Claude's reading: the app's record of that session, on Linux
  `~/.config/Claude/claude-code-sessions/*/*/local_*.json`, and the `wrap_up` call in its transcript
  tell which buttons it got, and a picture of the window shows the rest. The reply says what they
  showed, and the steps of such a test end at the user's last action, never at a look at the result.
  The user is asked only what neither tells, such as how something looks to them.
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
- A question whether the user has made a click, such as "Did you pick ...?", goes out only with
  steps that say, beside each control, where in the window it sits and, for one not on screen yet,
  such as a cookie banner, which click opens it: "and where would that clicking banner be?"
  [2027-01-01], asked after a reply took such a click from an article's text alone. Claude's
  reading: before it writes the steps, the session looks at the article's own pictures of those
  controls, since the text can name a button otherwise than the picture does, and at the app's
  window on the user's computer. The reply says which controls it saw in neither.
