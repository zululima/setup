---
name: models
description: The user's model effort picker, also called the model effort spawner, never the app's effort menu. Which Claude model and effort each kind of work runs on, when a task moves up to a stronger model, the cheaper picks for work a session starts when the limits run short, and the move to Sonnet 5.5 around a safeguards flag. Load before any other step at a prompt that starts software that is hard or open, research across many web sources or chart reading, before the reply that reports a second failed try at the same task, before starting or offering a subagent, a workflow agent or a session, before a step that reads how a device or program guards itself, such as its certificates, keys, remote access or serial numbers, and when a session was stopped by a safeguards flag.
---

# Models and effort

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
- A job the session asks about that is no part of the work the user gave it, such as the fix for a
  security hole that a hook's note names, is offered as a session of its own, however small it is.
  On the yes this session starts that one in the folder the job concerns, with `cwd` and `context`
  "fresh", does none of the job itself and goes on with its own work. The bullet below on a task
  running where it is typed is about the user's own prompts, not about such a job.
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
- A task runs in the session it is typed in, on that session's model and effort, with no question
  and no session started for it: handing a task on costs a second context and the turns that
  arrange it, more than a cheaper model saves, as What a session costs shows. The one move is up.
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
| A bounded step that needs judgement, such as summarising one file | Sonnet 5.5 (`sonnet`) | medium | Anthropic: move down to Sonnet or Haiku when a task is simpler |
| A mechanical step: a lookup, a listing, reading one value, a format check | Haiku 5.5 (`haiku`) | low | The same guidance |

- The table changes only when newer benchmarks back another pick, or when two or more independent
  trackers that rerun a fixed test on live models show a row's model has dropped. The dream
  workflow's `anthropic` source reads each model launch page and those trackers, and proposes the
  row as it would read, with the scores behind it. The research and chart rows still compare Fable
  5.2 with Opus 5.5: the Opus 5.6 launch page gives no score on their benchmarks.

## Safeguard flags

- The real-time cyber safeguards of Opus 5.5 and Fable 5.2 stop a session at the flagged message
  when its context reads like getting into a system, also in work that is not security work, such
  as reading a device's disk image to see how it installs and updates. Such work moves to Sonnet
  5.5, the one move to a cheaper model this skill makes, since a flag stops the work on any budget.
- Before a step that reads how a device or program guards itself, such as its certificates, keys,
  remote access settings, licence or bypass checks, or how it makes serial numbers or keys, a
  session on Opus 5.5 or Fable 5.2 stops and suggests moving to Sonnet 5.5: the next-step box asks
  whether it switches, with the yes first and a second button that goes on here on the current
  model. On the yes the session calls the usage mod's `switch_model` tool,
  `mcp__usage__switch_model`, with the model `claude-sonnet-5-5`, the effort `xhigh` and no session,
  which switches it once that turn ends, and ends the turn there with a next-step box that asks
  whether to go on with the step on Sonnet 5.5, Go on first. The `PreToolUse` hook
  `~/.claude/hooks/safeguard-step-ask.sh` puts such a Bash, Read or Grep call to the user first,
  with that suggestion, when it reads a private key or certificate, the keychain's secrets, a
  licence, serial or DRM check, or a firmware or disk image. A deny is the yes to the move, and an
  allow runs the call here and asks no more about that kind in the session.
- Every move to Sonnet 5.5 around a flag lands at xhigh, its strongest effort short of max: 61.5 on
  Terminal-Bench 4.0 against 28.8 at medium, which is its default in the model catalog, and 52.1
  on FrontierCode 1.1 against 36.5, so the work and the session's next choices, such as which model
  the task goes to after it, keep the judgement they had on Opus 5.5 at xhigh. The app's
  `set_session_model` changes the model alone and the session keeps its effort, so every move
  through it, the usage mod's switch included, names xhigh too. A transcript gives each response's
  effort but no line for an effort the app sets, so an effort that changes after a `/model` line
  there may come from such a call rather than from a saved level. `modelSettings` in
  `~/.claude/settings.json` saves xhigh for `claude-sonnet-5-5` for a change of model that takes
  the new model's saved level. Whether a pick in the model menu takes that level or keeps the
  session's effort is not checked: both are xhigh for a session that ran at xhigh on Opus 5.5.
- Claude Code also moves a flagged session to another model by itself, such as Opus 4.8 after a
  `cyber` flag on Opus 5.5, and keeps the session's effort: its transcript then holds a system
  entry whose `subtype` is `model_refusal_fallback`, with `originalModel` and `fallbackModel`.
  After such a move the desktop app refuses the session's own `set_session_model`, which the usage mod's
  switch goes through, and asks for the model menu instead, while `set_session_effort` still goes
  through. So such a session never calls `switch_model` with a model, which would leave it on the
  fallback model with the new effort alone: a move to Sonnet 5.5 there is the user's pick in the
  model menu, and the reply asks for that pick rather than reporting a switch.
- The `UserPromptSubmit` hook `~/.claude/hooks/safeguard-flag-suggest.sh` holds the first typed
  prompt of a session on Opus 5.5 or Fable 5.2 that names a vulnerability, an exploit, an
  injection, brute force or the like, before the model reads it, with a notice that suggests Sonnet
  5.5 or a rewording. Sent again it goes through, and the session is not asked again. It misses a
  flag that comes from what a session reads later, which the rule above on such steps is for. It
  keeps the prompt from the model, not from Anthropic: while Remote Control is on, the session's
  transcript is stored on Anthropic's servers, so no reply calls the hold a way to keep a message on
  the machine.
- A session that a flag stopped cannot reply. The same hook holds the first prompt sent to it after
  the block with a notice, and lets the next prompt through. The notice suggests picking Sonnet
  5.5 in the model menu for a `cyber` or `cryptanalysis` flag: the move was tried on cyber flags,
  and Anthropic's note on the cryptanalysis safeguards names no Sonnet model. For a flag of any other
  category, such as `frontier_llm`, or of none, it calls the move untried and names, as the other
  route, a new session whose first prompt says what the work is for. When the user shows another
  session such a block, by a screenshot of the card or in
  words, that session offers in its next-step box to move
  the stopped one to Sonnet 5.5, and on yes calls `set_session_model` on it with
  `claude-sonnet-5-5` and `set_session_effort` with `xhigh`, and sends it, with `send_message`, the
  task to go on from what it found. The stopped session's transcript holds the
  block as an assistant message whose `stop_reason` is `refusal`.
- The card's "Apply for verification" opens Anthropic's Cyber Verification Program, which is for
  security work. Its Defense Access tier takes individuals on Pro, Max and Ultra too, such as
  open-source maintainers and independent researchers, its other tiers organisations only. It asks
  for identity or business verification and data retention, and needs a second approval for work
  done for a customer. No reply recommends it for work that is not security work.

## What a session costs

- The rows are the strongest picks the plan's 5-hour limit carries through a working day, counted
  on 12 November 2026 from the transcripts under `~/.claude/projects` at API list prices. That
  limit holds about $108 of Fable 5.2. A window filled in 3 hours 30 minutes with 13 sessions and
  473 responses, every one on Fable 5.2, 312 at xhigh and 161 at high after a step down. Cache
  writes were 48% of its cost, output 34% and cache reads 18%.
- The model sets what a response costs, and the effort sets little of it: two thirds of the cost
  is the context each response carries, which is priced by the model. Per response since 9
  November 2026, Fable 5.2 cost $0.235 at xhigh over 1,204 responses and $0.198 at high over 621,
  and Opus 5.5 cost $0.090 at xhigh over 6,531. A lower effort ends a task in fewer responses,
  which is the saving a benchmark's cost per task shows, but each response costs nearly the same,
  so the limit fills almost as fast. A step down therefore changes the model, and no session is
  started only to lower the effort on the model it already runs on.
- A new session writes its context again before its task starts: about 65,000 tokens beyond the
  shared prompt, $1.04 on Fable 5.2 and $0.52 on Opus 5.5. Such writes, at a session's start and
  after its cache went cold, were 21% of the window that filled. So a task moves to another
  session only up to its row's model, and never when a few tool calls settle it.
- A session that only hands its task on costs more than that write, since it loads this skill,
  reads the limits, asks and waits for the answer. A window that filled in 2 hours 28 minutes on
  14 November 2026 held $156.05 over 1,336 responses in 27 sessions, 44% of it cache writes. Seven
  of those sessions, on Fable 5.2 at xhigh, ended by starting the session that did their task:
  $35.55 over 173 responses, 23% of the window. An Opus 5.5 session that handed its task to Sonnet
  5.5 that day cost $1.18 over 14 responses, which the 30% that Sonnet 5.5 saves pays back only on
  a task of about $5 on Opus 5.5. So no task is handed down to a cheaper model.
- The user's sessions on the Mac start on Opus 5.6 at xhigh, as the app's records of 22 December
  2026 show: the row of most tasks, so most tasks run where they are typed with no session started
  for them.

## Stepping down

- Before a session moves a task up or starts any work, such as a subagent, a workflow agent or a
  session, it reads the plan's limits with `get_usage`, once a task, after the start and detach
  that a yes to an offer of a session makes first, and pipes the result as it came to
  `~/.claude/skills/models/pace.sh`, which prints what the 5-hour limit and each weekly limit is
  on pace for, and a verdict. On `fits` or `unknown` the move is made and the work runs on its
  row. A task that stays where it is typed and starts no work needs no read.
- On `tight` no task moves up without the user's yes and no work starts on Fable 5.2, apart from
  research and chart reading in a subagent or a workflow agent, whose benchmarks put every Opus
  5.5 rung at a higher cost per task or far below. A task the pace keeps off its row is asked about
  before any step of it, and the turn ends with that question: the next-step box asks whether to
  move the task to its row's model and effort, and the reply gives what `pace.sh` printed for the
  limit that binds. Its first button, which Cmd+Enter presses, starts the fork on the task's row, as
  the bullet on moving a task up says. Its second runs the task on the second rung of its line
  below, with the limits in mind: here on this session's model and effort for software, where Opus
  5.5 at xhigh scores 12.9 points under its row, and in a subagent on that rung for research and
  chart reading.
- Right before a question under this section, the session reads the section from this file again:
  `~/.claude/hooks/claude-md-changed.sh` adds a change to this skill to the session's next prompt,
  so a change made since its last prompt would otherwise reach it only after the question, and a
  copy of this skill that loaded earlier in the session, one a compaction kept included, can be
  older than the file. The `PreToolUse` hook `~/.claude/hooks/models-reread.sh` sends back a
  `wrap_up` whose question or buttons name a model and an effort until the turn has read this file.
- A session keeps its own task whatever the verdict, and no reply asks to move it to a cheaper
  model. A reply that kept a task off its row for the limit, or started work on a second rung,
  gives what `pace.sh` printed for the limit that binds.
- Work a session starts while the pace is `tight`, such as a subagent, a workflow agent or a new
  session, is offered on its row and on the second rung of its line: Opus 5.6 at high for software
  and for everything else, and Fable 5.2 at low for research and chart reading, or Opus 5.5 at
  medium when the limit that binds is the weekly Fable one. The Sonnet and Haiku rows stay as they
  are. No such work starts before the user picks: the turn ends with a question in the next-step box
  that names both picks in full, its first button, which Cmd+Enter presses, starting the work on the
  model and effort of its row, the pick when the 5-hour and weekly limits are left out of the count,
  and its second on that rung, with the limits in mind. The reply gives what `pace.sh` printed for
  the limit that binds, and an offer to start a session asks the same way. The brief of a session
  started on such a rung says the user picked its model and effort for the pace, so that session
  keeps them and moves no task up.
- A reply that offers a session reads the limits again first, with `get_usage` and `pace.sh`,
  unless the session read them in the last 10 minutes, and a figure or time the offer or the brief
  gives for a limit is quoted from that read. When it has the 5-hour limit within 5 points of full,
  the question gives the reset time `pace.sh` printed and names the model and effort the task takes
  in the new window: its row's, or its rung's when a weekly limit is tight too. Its first button
  starts the task at that reset and its second starts it now, on the rung. On the first, the turn
  makes a one-time task under Scheduled for a minute after the reset in place of `start_session`.
  The scheduling tool takes a model but no effort, so the task's prompt holds the brief and has
  the session it opens start the brief's session on that model and effort as a spawner, with no
  question, since the user said yes.
- A session started on a second rung that has the context it needs and still gets the task wrong
  twice says so and names its row's model and effort, which the user picks in the app's model
  menu.

The first table gives the score of each model and effort, its cost per task in dollars at API
prices, and that cost as a share of Fable 5.2 at xhigh. A benchmark runs its task in a small
context, so its share between two models holds in the user's sessions, where Opus 5.5 at xhigh
costs 38% of Fable 5.2 at xhigh per response, and its share between two efforts of one model does
not: Fable 5.2 at high costs 84% of xhigh per response, not 47%.

| Task | Score and cost per task, strongest first | Benchmark |
|---|---|---|
| Software | Opus 5.6 xhigh 57.6, $3.12, 22%. Opus 5.6 low 56.2, $1.28, 9%. Opus 5.6 medium 56.0, $1.35, 10%. Opus 5.6 high 55.7, $1.82, 13%. Fable 5.2 xhigh 50.2, $14.19, 100%. Fable 5.2 high 46.2, $6.72, 47%. Opus 5.5 xhigh 44.7, $5.18, 37%. Fable 5.2 medium 38.8, $2.48, 17%. Opus 5.5 high 36.3, $2.42, 17%. Opus 5.5 medium 31.4, $1.70, 12% | FrontierCode 2.0 |
| Research | Fable 5.2 xhigh 80.6, $39.84, 100%. Fable 5.2 high 79.3, $29.20, 73%. Fable 5.2 medium 73.6, $15.71, 39%. Fable 5.2 low 71.4, $12.66, 32%. Opus 5.5 xhigh 71.3, $29.25, 73%. Opus 5.5 high 67.3, $17.31, 43%. Opus 5.5 medium 62.8, $11.40, 29% | WANDR |
| Charts, figures and screenshots | Fable 5.2 xhigh 71.4, $0.151, 100%. Fable 5.2 high 69.8, $0.068, 45%. Fable 5.2 medium 66.4, $0.035, 23%. Fable 5.2 low 64.2, $0.031, 21%. Opus 5.5 xhigh 62.4, $0.082, 54%. Opus 5.5 high 59.2, $0.032, 21%. Opus 5.5 medium 59.0, $0.025, 17% | Chartography |
| Everything else | Opus 5.6 xhigh 62, $3.95, 22%. Opus 5.6 high 61, $2.54, 14%. Opus 5.6 low 59, $1.69, 9%. Opus 5.6 medium 59, $1.91, 10%. Fable 5.2 xhigh 59, $18.26, 100%. Fable 5.2 high 58, $11, 60%. Fable 5.2 medium 54, $4.61, 25%. Opus 5.5 xhigh 54, $7.40, 41%. Fable 5.2 low 51, $3.74, 20%. Opus 5.5 high 48, $4.17, 23%. Opus 5.5 medium 45, $2.91, 16% | AA Intelligence Index v5.1 |
| Everything else | Fable 5.2 xhigh 73.4, $1.48, 100%. Fable 5.2 high 71.5, $0.63, 42%. Fable 5.2 medium 68.6, $0.21, 14%. Fable 5.2 low 68.4, $0.19, 13%. Opus 5.5 xhigh 66.4, $0.69, 47%. Opus 5.5 high 63.9, $0.29, 20%. Opus 5.5 medium 63.0, $0.17, 12% | Humanity's Last Exam with tools |

The second table gives Sonnet 5.5 beside Opus 5.5 from the Sonnet 5.5 launch page, whose charts
leave out Fable 5.2, with each cost per task as a share of Opus 5.5 at xhigh. On Humanity's Last
Exam with tools that page gives Sonnet 5.5 64.5 and Opus 5.5 67.7, with no effort or cost.

| Task | Score and cost per task, strongest first | Benchmark |
|---|---|---|
| Software | Opus 5.5 xhigh 66.4, $7.35, 100%. Opus 5.5 high 64.2, $3.88, 53%. Sonnet 5.5 xhigh 61.5, $5.30, 72%. Opus 5.5 medium 57.6, $2.94, 40%. Sonnet 5.5 high 43.0, $1.94, 26%. Sonnet 5.5 medium 28.8, $0.83, 11% | Terminal-Bench 4.0 |
| Software | Opus 5.5 medium 54.6, $0.80, 36%. Opus 5.5 high 54.0, $1.09, 48%. Sonnet 5.5 xhigh 52.1, $1.59, 71%. Opus 5.5 xhigh 51.4, $2.25, 100%. Sonnet 5.5 high 49.4, $0.42, 19%. Sonnet 5.5 medium 36.5, $0.24, 11% | FrontierCode 1.1, main set |
| Software | Opus 5.5 xhigh 56.0, $6.98, 100%. Opus 5.5 high 56.0, $3.97, 57%. Sonnet 5.5 xhigh 53.1, $3.88, 56%. Opus 5.5 medium 52.5, $2.91, 42%. Sonnet 5.5 high 47.8, $1.67, 24%. Sonnet 5.5 medium 39.2, $0.70, 10% | CursorBench 4.0 |
| Everything else | Opus 5.5 xhigh 1780, $12.27, 100%. Sonnet 5.5 xhigh 1746, $9.63, 79%. Opus 5.5 high 1705, $6.27, 51%. Opus 5.5 medium 1642, $4.40, 36%. Sonnet 5.5 high 1634, $3.95, 32%. Sonnet 5.5 medium 1461, $1.64, 13% | AA-Briefcase v1.1, Elo |

- Trackers, read on 18 December 2026: none flags a Claude model. MarginLab runs Claude Code itself
  on Opus 5.5 at high, 50 SWE-Bench-Pro tasks a day, so it catches a drop in Claude Code too: on 17
  December it gave 80% on the day and over 7 days and 79% over 30 days, against a 78% baseline from
  24 September to 26 November, with 12 points a day and 3.9 a week counted as noise. LiveNerf runs
  headless Claude Code on a Max plan, its CLI pinned at 2.1.280, on a frozen panel of 78 GPQA
  Diamond, MMLU-Pro and competition-math questions once a day: its last full window, days 61 to 70,
  puts Opus 5.5 3.2 points above launch week, standard error 2.6, and it calls a change only at 3
  points or more in two 10-day windows in a row, so after 86 days it finds none. Its Fable 5.2 line
  is no drop test, as the panel was set on Opus 5.5. AIStupidLevel, for 18 November to 18 December,
  gives coding pass rates of 93% for Opus 5.5, 91% for Fable 5.2 and 87% for Sonnet 5.5, from 7 bug
  fixes tried 7 times every 4 hours. NerfBench, read on 17 December as curl got a 403 on the 18th,
  last tested Opus 5.5 on 16 October, at 105.8% of its launch score. IsItNerfed shows only a test
  that draws a pelican riding a bicycle as SVG.
- The rungs and the tracker line change as the rows do: the dream workflow's `anthropic` source
  proposes each as it would read. A launch page's HTML holds the points of each cost chart as rows
  of series, cost, score and effort, which is where the costs per task come from.

Sources: the Claude Opus 5.6 and Sonnet 5.6 launch page, read on 22 December 2026,
[https://www.anthropic.com/claude-opus-5-6-and-sonnet-5-6](https://www.anthropic.com/claude-opus-5-6-and-sonnet-5-6),
Claude Fable 5.2 and Mythos 5.2 launch page, 9 November 2026,
[https://www.anthropic.com/claude-fable-and-mythos-5-2](https://www.anthropic.com/claude-fable-and-mythos-5-2),
the Claude Sonnet 5.5 launch page, 28 September 2026,
[https://www.anthropic.com/news/claude-sonnet-5-5](https://www.anthropic.com/news/claude-sonnet-5-5),
the model configuration page of the Claude Code docs,
[https://code.claude.com/docs/en/model-config](https://code.claude.com/docs/en/model-config),
Anthropic's post on choosing a model and effort level, 7 July 2026,
[https://www.claude.com/blog/claude-model-and-effort-level-in-claude-code](https://www.claude.com/blog/claude-model-and-effort-level-in-claude-code),
and the trackers:
[https://www.bridgebench.ai/nerf-bench](https://www.bridgebench.ai/nerf-bench),
[https://aistupidlevel.info](https://aistupidlevel.info),
[https://marginlab.ai/trackers/claude-code](https://marginlab.ai/trackers/claude-code),
[https://github.com/ninjahawk/livenerf](https://github.com/ninjahawk/livenerf) and
[https://isitnerfed.org](https://isitnerfed.org).
