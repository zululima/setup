---
trigger: prompt :: (ctrl|cmd)[ +-]?enter
trigger: prompt :: (^|[[:space:]])x[[:space:].!]*$|^x[[:space:]]
---

# A next-step box that was missing

- A message from the user that says the box or its Cmd+Enter button was missing, in any words, such
  as "no cmd enter", reports that it was missing and is never a request to leave it out: the session
  reads the reply before it, and when that reply's last line is no question, says so and writes the
  closing message again with one.

- `x` is that report in one letter, alone or as the first or last word of a prompt where it names
  nothing else, as in "yes x". The session runs the check below, gives its cause in one line and
  writes the closing message that had no box again in full. Anything else the prompt asks is done
  first, and the closing message of that work takes the old one's place.

- For a missing box the session first runs `~/.claude/hooks/missing-box-check.sh`, which makes the
  checks of the bullets below in one call for the reply before its last prompt and prints what each
  read, then the cause or `unexplained`. It also reads Claude Code's own record of the app's side
  questions, `subagents/model-calls/calls.jsonl.record` in the folder beside the transcript, which
  tells a question the app never asked, so a closed gate, from one asked with no answer in time and
  one answered. It logs each miss in `~/.claude/archive/next-step-box/missing-box/`. An unexplained
  one is reported as that, never with a guessed cause, and left to the log. A cold `claude -p` run
  of the side question tests only its wording, never the wait.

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
  question again, which gives the app a new try at the box.

- The M5 Air's app, claude-desktop 19.39161.7 as read from its `app.asar`, builds the box the same
  way. After each turn that ends normally it runs the side question, only when a feature flag, a CLI
  of 2.1.325 or later and the session's state let it: the gate stays shut for a session driven over
  Remote Control, as the bullet on Remote Control below says, and while a send of the session is
  deferred, waits for its echo or is held. A new message of the turn, such as a `Stop` hook's
  send-back, cancels the run. The model answers with one JSON object whose `ask` is the question its
  last message ends on, one decision of at most 100 characters; a last message that puts no decision
  gets no `ask`, and the box then shows only the recap. The app drops the run after 10 seconds. It
  logs only a request that throws, as `[AnswerBox] side question failed`; a timeout, a missing `ask`
  or a closed gate leave no line there, and Claude Code's record of side questions tells them apart,
  as the bullet on the check says. Work in the background, a turn that a task's end or a subagent's
  report opened, and a chat under the compaction limit do not close the gate.

- When the app drops a side question after 10 seconds, the `Stop` hook
  `~/.claude/hooks/missing-box-retry.sh` wakes the session once per prompt to write its closing
  message again, whole and with no tool call, and the app asks anew. It logs each retry in
  `retries-<system>.jsonl` beside the log of misses: for a miss the check calls dropped, a line at
  that time means the second try failed too.

- A side question that got no answer in 10 seconds, where most take 2 to 4, is checked against the
  network before the reply calls it slow: other requests of the app that timed out in the same
  seconds, such as `profile fetch failed` in `main.log`, and what the other sessions did then, such
  as a restart of the router. Both at once name the outage as the cause, and the next reply has its
  box again once the internet is back.

- One cause of a box missing under a correct last line, with no such log line, is known. In a chat
  just under the auto-compact limit, about 267,000 tokens with the window of 300,000 that
  `settings.json` sets, the side question itself passes the limit, and Claude Code compacts before
  it answers, which takes longer than the app waits. The `PreCompact` hook
  `~/.claude/hooks/side-question-no-compact.sh` holds that compaction for the side question alone,
  so the chat compacts at the next prompt instead. From about 264,000 tokens up, a figure the check
  prints, the session tests that hook first, with a chat of its own at the limit, unless the check
  calls the answer slow.

- A box that shows its question with no button for Cmd+Enter has one of the app's own actions, such
  as `merge`, as its first button. For a missing box the session reads `answerBox.actions` in the
  session's record `local_<id>.json` among the app's session records: an `action` first there that
  did not hold when the turn ended, such as `merge` on a draft pull request, is the cause. How to
  close a reply that asks to merge one stands in `~/.claude/on-demand/next-step-box.md`.

- A box stored with a recap alone, with no `ask` and no `actions` in `answerBox`, means the side
  question found no decision in the last line, as under "What would you like to work on?". The fault
  is the reply's question, not the app's: the session asks one that
  `~/.claude/on-demand/next-step-box.md` allows.

- A reply to a prompt that came from another device over Remote Control gets no box on any device.
  The app on the host, claude-desktop 19.39161.7 as read from its `app.asar`, skips the side
  question while Remote Control is on for the session and its latest prompt came from another
  device, or the session was started over Remote Control and no prompt has come from the host's own
  app yet. No setting opens that gate, and a prompt typed in the host's own app opens it again. The
  transcript row of a prompt from another device carries `queueSkipSlashCommands`, and the session's
  record `local_<id>.json` among the app's session records then holds `steeredByRemoteClient`. When
  the check names this gate, the reply says that a prompt typed on the host brings the box back.
  Another computer's desktop app can draw the box the host did build, and a button pressed there is
  itself a prompt from another device, so over Remote Control the buttons work at most once after
  each prompt typed on the host. That is Claude's inference from six answers, and a comment of the
  open issue
  [https://github.com/anthropics/claude-code/issues/106279](https://github.com/anthropics/claude-code/issues/106279)
  reports the box on a second Windows computer. On 2026-12-22 a question to archive the session, in
  the wording `~/.claude/on-demand/next-step-box.md` gives, showed no button on the other device all
  the same, with two reply buttons in the host's record, and the cause is open. No hook or wording
  rule changes for a miss on another device before the host's `answerBox.actions` is read. The phone
  apps never show the box, as the issue's other comments report. When the user says the box is
  missing on a remote session, the reply covers each device without asking which it was, and files
  no new issue for any.

- The same gate closes with nobody on another device. The app takes a slash command that a mod runs
  through `$.command.run` for a prompt from another device, and a message from a session that counts
  as steered makes the session that gets it count so too. The mark stays until the user types a
  prompt in the host's own app, so with Remote Control on every reply to a background task, a
  subagent or another session until then gets no box. The mod's command is the open issue
  [https://github.com/anthropics/claude-code/issues/119702](https://github.com/anthropics/claude-code/issues/119702),
  the message
  [https://github.com/anthropics/claude-code/issues/105614](https://github.com/anthropics/claude-code/issues/105614).
  The `usage` mod runs `/effort` only when the `ultracode` key of `settings.json` changes under an
  open session, never as one starts; one that runs a command at a session's start or on a timer
  brings the fault back. A message a mod submits with `$.prompt.submit` shuts the gate the same way,
  so the `Notification` hook `~/.claude/hooks/away-push-wake.sh` opens the turn of the `away-push`
  mod as a task's end, and a mod that needs a turn of its own takes that route too. The check names
  the mod and its command or message, and a message from another session as perhaps the cause, since
  only that session's own transcript shows whether it counted as steered.
