---
name: models
description: The user's model effort picker, also called the model effort spawner, never the app's effort menu. Which Claude model and effort each kind of work runs on, when a task moves up to a stronger model, the cheaper picks for work a session starts when the limits run short, and the move to Sonnet 5.5 around a safeguards flag. Load before any other step at a prompt on another topic than the session's work, which gets a new session, or one that starts software that is hard or open, research across many web sources or chart reading, before the reply that reports a second failed try at the same task, before starting or offering a subagent, a workflow agent or a session, before a step that reads how a device or program guards itself, such as its certificates, keys, remote access or serial numbers, and when a session was stopped by a safeguards flag.
---

# Models and effort

Three sections named here stand in files beside this one. Read the file before its step, unless this
session read it since its last compaction:

- `limits.md`, What a session costs and Stepping down: before saying which model fits a task,
  starting or offering any work and moving a task up, and again in each turn whose question names a
  model and an effort.
- `flags.md`, Safeguard flags: before a step that reads how a device or program guards itself, and
  when a safeguards flag stopped a session or moved it to another model.

A new rule for one of them goes into its file, which keeps this one under 19,000 characters, below
the 20,000 a compaction gives back whole.

## Picks

- Every piece of work a session starts runs on the model and effort of its task's row below, set
  through the starting tool's own fields: `model` and `effort` of the Agent tool, the `model` and
  `effort` options of a workflow's `agent()` and `model` and `effort` of `start_session`. The Agent
  tool and `agent()` take the row's short name, such as `fable`, and `start_session` and
  `set_session_model` its full id, such as `claude-fable-5-2`. A task that fits two rows takes the
  stronger one. This skill is the instruction the Agent tool's `effort` field waits for.
- `start_session` takes a model and effort only at or below the starting session's own. A session
  that needs another model or effort, both as its row gives them, starts with a prompt that asks it
  only to reply `ready` and run no tools, so its first turn costs next to nothing. It then gets
  `detach_session`, `set_session_model` and `set_session_effort`, which the app may ask the user to
  approve, and only then its task with `send_message`.
- No session nests under another. Every brief, a card's too, opens by telling its session to call
  `detach_session` with `self` before any other step, and a session another one started does so
  first, told or not. The session that started one also detaches it in the next message. It then
  reports nothing back, so the reply of a session that stays, one with work of its own left, links
  it, and a step that needs its result waits for the user to say it is done. A spawner archives
  itself instead. A spawner, a session that handed its task to another or started the next job's
  session with nothing else left in that sense, ends its turn with `archive_session` and `self`
  once `start_session`, `detach_session` and any send of the task returned without error, and
  writes no closing reply, link or prompt feedback, as its question named the model and effort. On
  an error it stays and says so. Before the archive it calls `wrap_up` with a recap alone. A session that used `hand_off_to_session` to
  answer a new message is no spawner, since it answers. The brief of a session a spawner starts
  also gives the spawner's `local_` id and tells its session to call `archive_session` on it before
  its first closing reply unless `get_session` shows it archived, and not to mention that.
- The window layout of the desktop app is the user's. A session started from this one is never
  opened in a split pane, a window or the main pane unless the user asks for that, and a session
  that stays links it in its reply.
- A tool that cannot set the model or effort its row asks for is named in the reply with that row.
- A brief, for a subagent, a workflow agent or a session, never asks its agent to get past an
  access control, such as a paywall, a sign-in or a block on automated reads, through an archived
  copy or another endpoint: auto mode refuses to start such work as unauthorized access, whatever
  its model. The brief asks for each page the agent could not read to be named, and the session
  reads those in Claude in Chrome, where the user's own sign-ins hold, or names them as not read.
- A multi-agent workflow starts only when the user asks for one or runs a workflow command, or
  while ultracode is on, by `"ultracode": true` in `settings.json` or `/effort ultracode`, which is
  that ask for every task a workflow suits. With ultracode off, propose one, with a rough token
  cost, only for a task it suits. `workflowKeywordTriggerEnabled` is `false` in `settings.json`, so
  the word ultracode in a prompt opts in to nothing.
- A workflow suits read-only work across a wide area: a deep review of a large diff, research
  across several read-only sources, or a sweep of a codebase against one rule. It does not suit
  work that needs the local stack or the shared checkout, changes to one source tree or one build,
  timed runs that need a quiet machine, steps that each need the one before, or a saved workflow
  such as dream, which starts its own agents. While ultracode is on, such a task runs without a
  workflow, and the closing message of the turn that starts it tells the user to turn ultracode off
  in that session, why it would make this task worse, and gives `/effort ultracode off` in a `text`
  block, once a session. A task that a few tool calls settle runs without a workflow too and gets
  no such line.
- An offer to start a session is a question in the next-step box, never a `start_session` card,
  neither an "own_initiative" proposal nor an "offer": the question names the task with the
  session's model and effort in full, its first button, which one shortcut presses, is the yes,
  and on that yes the session starts it with `start_session` and "user_asked". The question and
  its first button always name the model and effort of the task's row, also when the pace is
  `tight`; then its second button starts the task on the rung Stepping down gives, with the limits
  in mind.
- Jobs that each wait for a session of their own, such as a review, a fix and a setup step saved for
  later, are offered together in one question, never one per reply and never as prompts for the user
  to paste: the question names every job with the model and effort they share, and its first button
  starts them all. The reply above it gives each job a line with what its session does and what it
  will need from the user, so the user can type the names of only some. Jobs whose rows differ are
  named with each one's own model and effort. On the yes the turn calls `start_session` once per job
  in its first message and `detach_session` for each in its next. Two jobs that change the same
  files go into one session or start one after the other.
- A job the session asks about that is no part of the work the user gave it, such as the fix for a
  security hole that a hook's note names, is offered as a session of its own, however small it is.
  On the yes this session starts that one in the folder the job concerns, with `cwd` and `context`
  "fresh", does none of the job itself and goes on with its own work. A job on another topic always
  gets a new session: no reply offers to do it here or through a subagent, also when the app refuses
  the start. The user's step is then to open one session the reply names and paste a prompt there,
  never a condition to match, such as "a session you opened yourself". While the user works over
  Remote Control, such as from a phone, the app starts no session in another folder, so the session
  leaves `cwd` out there and starts the job in its own folder with `use_worktree` false, and the
  brief names the folder the job is in, the memory index and `CLAUDE.md` to read there, and this
  session's folder as one to change nothing in.
- A prompt the user types on another topic than the session's work starts a new session the same
  way, at once and with no question. Its brief quotes the prompt word for word, so its commits can
  quote it, and this session does none of the task and links the new session in its reply. A quick
  question is answered here. A follow-up, a correction or a rule for later sessions is no other
  topic.
- No reply suggests a task, as an offer, a next step or a job named for later, that another session
  has already suggested to the user or already works on. In the turn of the suggestion, before it,
  the session reads `list_sessions` for a session on that task and, with `list_events`, which wakes
  no session, the last reply of each session that may have suggested it, such as the day's `gm`
  session and the other sessions of the same project. A task found there is not suggested again, in
  the reply or in its next-step box.
- The turn that the yes opens makes `start_session` its first call and `detach_session` its next
  message, before any other step, `get_usage` and loading a skill included. The app posts its
  "moved to top level" banner when the session that calls `detach_session` is not the one on
  screen, and the person who pressed yes may move to another session within seconds. A started
  session that needs another model or effort gets `set_session_model` and `set_session_effort`
  right after the detach, in the same way.
- The reply that asks, like the one of a session that stays and links a session it started, names
  that session's model and effort and says why they are the best for it: what in its task puts it
  on its row, and what the score or guidance behind the row means for that task, such as that a
  crash whose cause is not yet found is software, where Opus 5.6 at xhigh scores above Fable 5.2 at
  every effort. The reason is written for that session's task, never the row's last cell copied as
  it stands. A spawner writes no reply after the start, so the question that asked is where its
  model, effort and reason stand.
- No row uses max effort: on software Opus 5.6 and Fable 5.2 both score lower there than at xhigh,
  Opus 5.6 56.0 against 57.6 for four times the cost per task. No row uses Fable 5.2 at xhigh
  either: on software Opus 5.6 beats it at every effort, and the 5-hour limit cannot carry it, as
  What a session costs shows.
- A task on the session's own topic runs in the session it is typed in, on that session's model and
  effort, with no question and no session started for it: handing a task on costs a second context
  and the turns that arrange it, more than a cheaper model saves, as What a session costs shows. The
  one move is up, apart from the offer there for a session with little room left.
  A session that switches its own model or effort, with the usage mod's `switch_model`, gets the
  new one only once its turn ends, after the task it was for, so at a prompt that starts software
  that is hard or open, research across many web sources or chart reading, each more than a few tool
  calls, it reads them with `get_session` and `self`. In a session on Opus 5.5 or a cheaper model
  for such software, or on a cheaper model than Fable 5.2 for the other two, the task goes to a new
  session on its row, after a question when the pace is `tight`, as Stepping down says: started as
  above, with `context` "fork" so it holds this conversation, and with a task that asks it to carry
  out the user's last prompt there, so the prompt stays the user's own in its log and its commits.
  This session does none of it: a session that stays links that one in its reply and says the work
  goes on there, and a spawner writes no reply, so no question named the fork's model and effort and
  its task asks the fork's first reply to say them, with why, as the sentence below does. Every
  other task runs here, also in a session on a model that costs more than its row's, such as a draft
  in a session on Fable 5.2: the user picked that model, and no reply asks to move the task down.
  When the session's model or effort is not its task's row's, the first line of the reply that
  starts the task says so in a full sentence of plain words: which model and effort this skill gives
  that kind of task and which the session runs on, such as "This skill gives software like this to
  Opus 5.6 at xhigh, and this session runs on Opus 5.5 at xhigh". No line a reply writes under this
  skill opens with a label before a colon, such as the task's kind, which reads as a question put to
  the user, and none uses this skill's own words row, rung or tight: it names the model, the effort
  and the limit, and says of the limit how full it is and what it is on pace for. A session whose
  opening prompt says the user picked its model and effort for the pace keeps them, as Stepping down
  says. That settles its own model and effort only: it still loads this skill before it starts or
  proposes a session, and its reply names that session's model and effort as the bullet above says.
- A session whose context is over half full, as `get_usage` with `self` reports it, sends work of
  more than a few tool calls to a subagent on the model and effort of the work's row, without
  asking, while the limits allow: every reply of such a session carries its whole context, and a
  subagent starts from its brief alone. That read gives the limits too, which go to `pace.sh` as
  Stepping down says, and on `tight` its question comes first. The reply names the subagent's
  model and effort.
- A task that shows itself hard only after it began is offered a move up, never moved without a
  question. When a session on Opus 5.5 or a cheaper model has the context it needs and still got a
  task wrong twice, the reply that reports the second failure offers a session on Opus 5.6 at xhigh
  for it: the strongest pick on software, 57.6 on FrontierCode 2.0 against 44.7 for Opus 5.5 at
  xhigh, for 60% of the cost per task. A session already on it has no stronger model to offer and
  says so. The offer comes once a task, on that model and effort also while the pace is `tight`, and
  on yes the task goes there as a fork, as above.
- The Mac and the Linux desktop sign in to one Claude account and share its limits, the weekly
  Fable one included, so no task moves to the other machine for a limit. Where
  `set_session_model` or a subagent refuses Fable 5.2 with a 429 error, the task is offered as
  Stepping down offers a session at a full 5-hour limit: its first button starts it at the reset
  `pace.sh` prints, and its second now, on its rung.
- Work a session starts or offers, a session, a subagent or a workflow agent, gets its machine
  with its model and effort, the M5 Air or the CachyOS desktop, from what the task needs. Work
  that builds, signs or installs for Apple devices, such as an iPhone or Apple Watch app with
  Xcode, or that reads or changes the Mac, its apps, settings, files or screen, or the iPhone
  through it, runs on the M5 Air. Work on the desktop's own setup, packages, games or screen runs
  on the CachyOS desktop. Other work, such as web research or a document, runs on the machine of
  the session that starts it. Work for the other machine goes there as a prompt file, as
  `~/.claude/on-demand/other-machine.md` says, never as a session or subagent here, and its first
  line names its model and effort, such as `model: fable effort: high`. A file cannot fork this
  conversation, so it carries what the session found and the user's words the task rests on. The
  question that offers the work names its machine beside its model and effort, its buttons too,
  and the reply says what in the task needs that machine.

| Task | Model | Effort | Benchmarks behind it |
|---|---|---|---|
| Software: building, changing, debugging or reviewing code, scripts, hooks, skills and workflows, also when it is hard or open, such as a cause not yet found, a design decision or a change across layers | Opus 5.6 (`opus`) | xhigh | FrontierCode 2.0: 57.6 at xhigh, Fable 5.2 50.2 and Opus 5.5 44.7 at xhigh, for 22% and 60% of their cost per task. Terminal-Bench 4.1: 73.0, Opus 5.5 69.2, Fable 5.2 68.0 |
| Research across many web sources and collecting data from them | Fable 5.2 (`fable`) | medium | WANDR: medium matches Opus 5.5's top score for about 40% of its cost per task |
| Reading charts, figures and screenshots | Fable 5.2 (`fable`) | medium | Chartography: 66.4 at medium, Opus 5.5 64.4 at max, for under a tenth of the cost |
| Everything else: writing, drafts, documents, planning and questions | Opus 5.6 (`opus`) | xhigh | AA Intelligence Index v5.1: 62 at xhigh, Fable 5.2 59 and Opus 5.5 54 at xhigh, for 22% and 53% of their cost per task, and 65 at max for three times the cost |
| A bounded step that needs judgement, such as summarising one file | Sonnet 5.6 (`sonnet`) | medium | FrontierCode 2.0: 47 at medium for $0.59 a task, Sonnet 5.5 15 for $0.37. Anthropic: move down to Sonnet or Haiku when a task is simpler |
| A mechanical step: a lookup, a listing, reading one value, a format check | Haiku 5.5 (`haiku`) | low | The same guidance |

- The table changes only when newer benchmarks back another pick, or when two or more independent
  trackers that rerun a fixed test on live models show a row's model has dropped. The dream
  workflow's `anthropic` source reads each model launch page and those trackers, and proposes the
  row as it would read, with the scores behind it. The research and chart rows still compare Fable
  5.2 with Opus 5.5: the Opus 5.6 launch page gives no score on their benchmarks. A change of the
  software row also goes into the `hi inbox` line of `~/.claude/hooks/prompt-inbox.sh`.
- A model can come out after this skill's last edit. When the model list in the system prompt names
  a higher version than this skill's files give for its family, or a family they lack, the session
  reads that model's launch page in the same turn, before it says which model or effort is best or
  starts or offers work on one, and answers from the scores there beside the table's. In that turn
  it also brings this skill up to date without asking, as the rule on a wrong or stale fact in
  `~/.claude/CLAUDE.md` says, and names the model here even when no row changes. The reply says what
  the table lacked and names the commit. A subagent or workflow agent changes nothing and names the
  gap in its report. The `PostToolUse` hook `~/.claude/hooks/models-current.sh` lists such versions
  when this skill loads.
