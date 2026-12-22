---
trigger: prompt :: (ctrl|cmd)[ +-]?enter
---

# A next-step box that was missing

- A message from the user that says the box or its Cmd+Enter button was missing, in any words, such
  as "no cmd enter", reports that it was missing and is never a request to leave it out: the session
  reads the reply before it, and when that reply's last line is no question, says so and writes the
  closing message again with one.

- A session with no `wrap_up` tool, as every session on the CachyOS desktop, gets its box from a
  side question the desktop app asks Claude Code once the turn ends and drops after 10 seconds, as
  the app's code shows in claude-desktop 19.9903.1. The box comes from the turn's last message
  alone, so a turn that a `Stop` hook sent back ends on its closing message written again in full,
  never on a note that the message stands. A box missing under a reply whose question stood alone on
  the last line of the turn's last message is that side question failing, filed as
  [https://github.com/anthropics/claude-code/issues/117598](https://github.com/anthropics/claude-code/issues/117598).
  When the user asks where the box or its Ctrl+Enter button went, the session reads that turn's last
  message in the transcript, what a hook had it write after the closing message included, checks its
  last line against the rules in `~/.claude/on-demand/next-step-box.md`, reads
  `~/.config/Claude/logs/main.log`, on macOS `~/Library/Logs/Claude/main.log`, for an `[AnswerBox]`
  line at that turn's end, gives what both showed and links the issue with its state from `gh issue
  view`. It changes no rule for a failure the closing line did not cause. Its reply ends on the
  question again, and so gives the app a new try at the box, as any new prompt does, "no cmd enter"
  included: that is what the user can say after such a failure, and whether a second try succeeds
  after a failed one is not tested.

- The M5 Air's app, claude-desktop 19.39161.7 as read from its `app.asar`, builds the box the same
  way. After each turn that ends normally it runs the side question, only when a feature flag, a CLI
  of 2.1.325 or later and the session's state let it: the gate stays shut for a session driven over
  Remote Control, as the bullet on Remote Control below says, and while a send of the session is
  deferred, waits for its echo or is held. A new message of the turn, such as a `Stop` hook's
  send-back, cancels the run. The model answers with one JSON object whose `ask` is the question its
  last message ends on, one decision of at most 100 characters; a last message that puts no decision
  gets no `ask`, and the box then shows only the recap. The app drops the run after 10 seconds. It
  logs only a request that throws, as `[AnswerBox] side question failed`; a timeout, a missing `ask`
  or a closed gate leave no line, and the outcome goes to the app's telemetry alone.

- One cause of a box missing under a correct last line, with no such log line, is known. In a chat
  just under the auto-compact limit, about 217,000 tokens with the window of 250,000 that
  `settings.json` sets, the side question itself passes the limit, and Claude Code compacts before
  it answers, which takes longer than the app waits. The `PreCompact` hook
  `~/.claude/hooks/side-question-no-compact.sh` holds that compaction for the side question alone,
  so the chat compacts at the next prompt instead. For a missing box the session adds up the last
  message's `usage` in the transcript, its input, cache reads, cache writes and output: from about
  214,000 up, it checks that hook first, with a chat of its own at the limit. Under that, it checks
  the box's first button and the Remote Control gate, as the next two bullets say, and a miss that
  none of them explains is named as one no test has explained, never with a guessed cause.

- A box that shows its question with no button for Cmd+Enter has one of the app's own actions, such
  as `merge`, as its first button. For a missing box the session reads `answerBox.actions` in the
  session's record `local_<id>.json` among the app's session records: an `action` first there that
  did not hold when the turn ended, such as `merge` on a draft pull request, is the cause. How to
  close a reply that asks to merge one stands in `~/.claude/on-demand/next-step-box.md`.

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
