---
trigger: tool :: ^mcp__ccd_turn__wrap_up$ :: . :: context
trigger: prompt :: (ctrl|cmd)[ +-]?enter
---

# The next-step box

- A session with no `wrap_up` tool, as every session on the CachyOS desktop, gets its box from a
  side question the desktop app asks Claude Code once the turn ends and drops after 10 seconds, as
  the app's code shows in claude-desktop 19.9903.1. The box comes from the turn's last message alone,
  so a turn that a `Stop` hook sent back ends on its closing message written again in full, never on
  a note that the message stands. A box missing under a reply whose question stood alone on the last
  line of the turn's last message is that side question failing, filed as
  [https://github.com/anthropics/claude-code/issues/117598](https://github.com/anthropics/claude-code/issues/117598).
  When the user asks where the box or its Ctrl+Enter button went, the session reads that turn's last
  message in the transcript, what a hook had it write after the closing message included, checks its
  last line against the rules here, reads `~/.config/Claude/logs/main.log`, on macOS
  `~/Library/Logs/Claude/main.log`, for an `[AnswerBox]` line at that turn's end, gives what both
  showed and links the issue with its state from `gh issue view`. It changes no rule for a failure
  the closing line did not cause. Its reply ends on the question again, and so gives the app a new
  try at the box, as any new prompt does, "no cmd enter" included: that is what the user can say
  after such a failure, and whether a second try succeeds after a failed one is not tested.

- The M5 Air's app, claude-desktop 19.39161.7 as read from its `app.asar`, builds the box the same
  way. After each turn that ends normally it runs the side question, only when a feature flag, a CLI
  of 2.1.325 or later and the session's state let it: the gate stays shut for a session driven over
  Remote Control, as the bullet on Remote Control below says, and while a send of the session is
  deferred, waits for its echo or is held. A new message of the turn, such as a `Stop` hook's
  send-back, cancels the run. The model answers with one JSON
  object whose `ask` is the question its last message ends on, one decision of at most 100
  characters; a last message that puts no decision gets no `ask`, and the box then shows only the
  recap. The app drops the run after 10 seconds. It logs only a request that throws, as
  `[AnswerBox] side question failed`; a timeout, a missing `ask` or a closed gate leave no line, and
  the outcome goes to the app's telemetry alone.

- One cause of a box missing under a correct last line, with no such log line, is known. In a chat
  just under the auto-compact limit, about 217,000 tokens with the window of 250,000 that
  `settings.json` sets, the side question itself passes the limit, and Claude Code compacts before
  it answers, which takes longer than the app waits. The `PreCompact` hook
  `~/.claude/hooks/side-question-no-compact.sh` holds that compaction for the side question alone,
  so the chat compacts at the next prompt instead. For a missing box the session adds up the last
  message's `usage` in the transcript, its input, cache reads, cache writes and output: from about
  214,000 up, it checks that hook first, with a chat of its own at the limit. Under that, it checks
  the Remote Control gate of the bullet below, and a miss that neither explains is named as one no
  test has explained, never with a guessed cause.

- The box is drawn from the last line of the turn's last message alone, so a reply whose last line
  is no question gets none, and that is no app fault. Every reply of every session ends on its
  box question: one that only reports a read or a finished action, one that a `Stop` hook sent
  back and one for which the app's own instructions say a turn with nothing pending ends without a
  question included. When nothing else is left, the question asks whether to archive the session.
  A message from the user that says the box or its Cmd+Enter button was missing, in any words, such
  as "no cmd enter", reports that it was missing and is never a request to leave it out: the
  session reads the reply before it, and when that reply's last line is no question, says so and
  writes the closing message again with one. The question on that last line is one decision the
  `ask` can carry whole: at most 100 characters, with its task and its picks in their shortest full
  words, such as "Start the build on Fable 5.2 at high effort, or on Opus 5.5 at xhigh?", and how
  long each pick takes and what it costs in the options above it. The app's code holds no test on
  the question's length, so whether a longer one costs the buttons is not tested. The `Stop` hook
  `~/.claude/hooks/stop-prose-lint.sh` sends back once a turn with no `wrap_up` call whose last line
  is a question over 100 characters.

- A reply to a prompt that came from another device over Remote Control gets no box on any device.
  The app on the host, claude-desktop 19.39161.7 as read from its `app.asar`, skips the side
  question while Remote Control is on for the session and its latest prompt came from another
  device, or the session was started over Remote Control and no prompt has come from the host's own
  app yet. No setting opens that gate, and a prompt typed in the host's own app opens it again. The
  transcript row of a prompt from another device carries `queueSkipSlashCommands`, and the session's
  record `local_<id>.json` among the app's session records then holds `steeredByRemoteClient`: on
  the CachyOS desktop on 2026-12-22 none of the 109 boxes those records stored followed a prompt
  with that mark. For a missing box the session reads that mark on the prompt the reply answered,
  and with it names this gate as the cause and says that a prompt typed on the host brings the box
  back. Another computer's desktop app draws the box the host did build, and a button pressed there
  is itself a prompt from another device, so over Remote Control the buttons work once after each
  prompt typed on the host. That is Claude's inference from six answers in December 2026, such as
  "Yes, back it up", and a comment of the open issue
  [https://github.com/anthropics/claude-code/issues/106279](https://github.com/anthropics/claude-code/issues/106279)
  reports the box on a second Windows computer. The phone apps never show it, as its other comments
  report. When the user says the box is missing on a remote session, the reply covers each device
  without asking which it was, and files no new issue for any.

- The question whether to archive the session reads "Shall I archive this session now that its
  handoff is written?", with Archive as a reply button first and Not yet second, and no button is
  the app's `archive` action. The app turns that action, or a bare question to archive the session,
  into a control of its own that Cmd+Enter does not press, and the box then shows its question with
  no button to press. The session writes its handoff before it asks, so on Archive its first call
  is `archive_session` with `self`, seconds after the click. The app posts a "Claude archived"
  banner when auto mode approves that call while the user views another session, checking no
  notification setting, as its code shows in claude-desktop 19.39161.4.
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
- A step of the session's that a wait on someone else holds up and that needs the user's go, such
  as a copy that takes the Mac over, is still asked in the box ahead, as in "ready for the copy
  once the watch is in?".
- A step the user can take only once a run the session can watch has ended, such as a test that
  waits on a scheduled task, a prompt on another machine or a CI run, is asked about only after that
  run. The session starts a background wait on the run's trace, such as its report file, named as
  `~/.claude/on-demand/background-runs.md` says, and ends the turn with that wait in flight and no
  box question, the reply naming the run and when the question will come. The turn that the wait's
  end starts reads the result and asks whether the step is done, Done first. A step whose wait the
  session cannot watch is asked about at once.
- A button that picks a lettered option is read on its own, so its label never names less than the
  option holds. An option of several items, such as a router, a switch and cables, is named by a
  word that covers all of them, with its total where it fits, as in "a, bundle 127.95 €", never by
  some of its items, which reads as the option without the rest.
