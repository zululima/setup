---
trigger: tool :: ^mcp__ccd_turn__wrap_up$ :: "action":"archive" :: block
trigger: tool :: ^mcp__ccd_turn__wrap_up$ :: actions[^[]*\[\{[^{}]*label[^[:alnum:]]+[^"]*(build|rakenna|sovellu|[^[:alpha:]]app([^[:alpha:]]|$)) :: context
trigger: tool :: ^mcp__ccd_turn__wrap_up$ :: label[^[:alnum:]]+[^"]*(build|rakenna|sovellu|[^[:alpha:]]app([^[:alpha:]]|$)) :: block
trigger: tool :: ^mcp__ccd_turn__wrap_up$ :: . :: context
trigger: prompt :: (ctrl|cmd)[ +-]?enter
trigger: prompt :: (^|[[:space:]])x[[:space:].!]*$|^x[[:space:]]
---

# The next-step box

- What to check when the user says that the box or its button was missing stands in
  `~/.claude/on-demand/missing-box.md`.

- A question whose yes merges a pull request has this sentence right above it, as a paragraph of its
  own: `The app has no merge button for this pull request, so answer "Yes, merge it" or "Not yet".`
  In Finnish it is `Sovelluksella ei ole yhdistämispainiketta tälle pull requestille, joten vastaa
  "Kyllä, yhdistä" tai "Ei vielä".` Without it the side question gives the app's own `merge` action
  as the first button, and the app draws that one only on an open pull request that is approved, has
  green checks and no conflict, which no pull request of the user's own is while nobody reviews it.
  Cmd+Enter presses the first button alone, so with that one not drawn it presses nothing, as the
  window code of claude-desktop 19.39161.7 shows. Run on Opus 5.6 with the app's own side question,
  a sentence that gave the reason gave reply buttons in 19 of 19 runs, one that only named the two
  replies in 1 of 6, and a question alone, in eight wordings, in 0 of 25. The `Stop` hook
  `~/.claude/hooks/stop-prose-lint.sh` sends back once a turn with no `wrap_up` call whose last line
  asks to merge a pull request with no such sentence.

- The app's other actions, `commit`, `create_pr`, `fix_ci`, `address_comments`, `resolve_conflicts`
  and `verify`, are first buttons of the same kind, tested with the app's own side question on Opus
  5.6, five runs a wording:
  - No question asks to commit, and no text above a question on putting something in offers a
    commit, such as an option `I commit it from here`: either gave the `commit` action in 20 of 20
    runs, with a sentence like the merge one too. A commit needs no ask, also on a branch a cold
    session works on, as `~/.claude/on-demand/session-messages.md` says. Where a real choice is
    left, the question names that choice and no commit, which gave reply buttons in 25 of 25.
  - A question whose yes opens a pull request, fixes a failing check, answers review comments,
    resolves a conflict or tries the result in the running app has a sentence of the merge one's
    kind above it that names the thing: `The app has no button for this pull request, so answer
    "Yes, open it" or "Not yet".`, or `for this check`, `for these comments` or `for this conflict`.
    That gave reply buttons in 29 of 30 runs, one that says only `for this` in 0 of 20, and the
    question alone in 0 of 25.
  - The same hook sends back a question that asks to commit, or to put something in under a text
    that offers a commit, and one that asks to open a pull request with no such sentence.

- The box is drawn from the last line of the turn's last message alone, so a reply whose last line
  is no question gets none, and that is no app fault. Every reply of every session ends on its box
  question: one that only reports a read or a finished action, one that a `Stop` hook sent back and
  one for which the app's own instructions say a turn with nothing pending ends without a question
  included. The exceptions, which the `Stop` hook `~/.claude/hooks/archive-when-done.sh` lets
  through, are a started session's first reply `ready`, a turn that ends beside a background
  run and leaves the user no choice or step, a turn that archives its own session, and a reply of
  a prompt spawner's session, which runs in a terminal that draws no box. A choice or step beside a
  run in flight, such as taking a step now in place of waiting, plugging in a drive for later or a
  go for the step after the run, is that reply's box question, never a sentence such as "tell me
  if you'd rather not wait", which gives Cmd+Enter nothing to press. When nothing else is left, the
  question asks whether to archive the session. The question on that last line is one decision the
  `ask` can carry whole: at most 100 characters, with its task and its picks in their shortest full
  words, such as "Start the build on Fable 5.2 at high effort, or on Opus 5.5 at xhigh?", and how
  long each pick takes and what it costs in the options above it. The app's code holds no test on
  the question's length, so whether a longer one costs the buttons is not tested. The `Stop` hook
  `~/.claude/hooks/stop-prose-lint.sh` sends back once a turn with no `wrap_up` call whose last line
  is a question over 100 characters.

- The question on the last line is one a button can answer, with a yes or a pick. One that leaves
  the answer open, such as "What would you like to work on?", puts no decision to the user, so the
  app keeps a box with a recap alone and draws no button. With nothing left to do or ask, as after
  a greeting with nothing waiting, the reply asks whether to archive the session instead. The same
  hook sends such a question back once, and lets one through that only a fact of the user's
  answers, such as a number printed on a label.

- The question whether to archive the session reads "Shall I archive this session now that its
  handoff is written?", with Archive as a reply button first and Not yet second, and no button is
  the app's `archive` action. The app turns that action, or a bare question to archive the session,
  into a control of its own that Cmd+Enter does not press, and the box then shows its question with
  no button to press. A reply in Finnish asks "Arkistoinko tämän session?", with "Kyllä, arkistoi"
  first and "Ei vielä" second, which the app draws as replies. The session writes its handoff before
  it asks, so on Archive its first call is `archive_session` with `self`, seconds after the click.
  The app posts a "Claude archived" banner when auto mode approves that call while the user views
  another session, checking no notification setting, as its code shows in claude-desktop 19.39161.4.
- The archive question waits while the closing message names a part of the task as still open, such
  as a security hole it lists as left. That part is left to do until its fix was tried here and
  failed, or the user declined it: the session tries it in that turn, and asks about it when only
  the user can settle it. A part that waits for days on someone else holds the question back only
  while the step after that wait lacks the user's go, which the box asks for.
- A turn that asks the user anything calls the box with that question, a short answer or a question
  about what a word meant included, since the app draws no buttons for a question in the text
  alone. A question still open from an earlier reply, such as whether to archive the session, goes
  into the box again once the question that held it back is answered.
- When a step the user takes leaves a trace a tool reads, such as a reply in another session, a
  merge, a push or a sent message, the session reads that trace in the turn of each reply that
  lists the step and before any box question about it: `get_session` and `list_events` for a
  session, which wake none, `gh` for a pull request and the connector for a message. A step the
  trace shows done leaves the list and the box, and the reply says what the read showed. The box
  asks only about a step whose trace shows it still open or that leaves none, and after a Done the
  session reads the trace again before it goes on.
- A question about what a screen shows, such as whether a button is still there, is the session's to
  answer from a picture of that window, taken as `~/.claude/on-demand/screen-captures.md` says. A
  test of something that shows only once a turn has ended, such as this box, takes its picture
  itself, with a command that waits until a window shows the session, and the session reads it in
  its next turn. The user is asked only where the session can take no such picture, such as on the
  iPhone, and the question names the device, as in "On the Mac, are the buttons still there?".
- A step of the session's that a wait on someone else holds up and that needs the user's go, such
  as a copy that takes the Mac over, is still asked in the box ahead, as in "ready for the copy
  once the watch is in?".
- A step the user can take only once a run the session can watch has ended, such as a test that
  waits on a scheduled task, a prompt on another machine or a CI run, is asked about only after that
  run. The session starts a background wait on the run's trace, such as its report file, named as
  `~/.claude/on-demand/background-runs.md` says, and ends the turn with that wait in flight and no
  box question, the reply naming the run and when the question will come. The turn that the wait's
  end starts reads the result and asks whether the step is done, its first button naming the
  step, such as "Sent to Sam". A step whose wait the session cannot watch is asked about at once.
- When one of the answers to a question is that the session builds an app, that answer is the first
  button, which Cmd+Enter presses, and option `a` in a lettered list, also when the session would
  pick another, such as an app from the store. The reply then says in a line which one it would pick
  and why. The question is worded so that the build is its yes, as in "Shall I build the app?".
- A button that picks a lettered option is read on its own, so its label never names less than the
  option holds. An option of several items, such as a router, a switch and cables, is named by a
  word that covers all of them, with its total where it fits, as in "a, bundle 127.95 €", never by
  some of its items, which reads as the option without the rest.
