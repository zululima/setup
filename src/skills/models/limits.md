# Limits, costs and scores

Part of the `models` skill, whose `SKILL.md` says before which step to read this file. The private
`~/.claude/about-me/models.md` may hold picks of the user's own: when it exists, read it with this
file, and a task it names takes its pick in place of the table's. What it says stays out of every
text someone else reads.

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
  session only up to its row's model, and never when a few tool calls settle it. The one exception
  is the offer in the next bullet: in the session it was written for, each compaction on 23 December
  2026 wrote about 195,000 tokens, three times what a new session writes.
- A session that `~/.claude/hooks/context-floor.sh` says has little room left after its compactions
  finishes the part in hand, and its closing reply, when work is left, offers to go on in a new
  session, which starts with far more room. It first brings `handoff.md` up to date, with what still
  waits on the user, and asks "Go on in a new session on Opus 5.6 at xhigh effort, or here?", with
  its own model and effort and the new session first. On that yes the new session starts with
  `context` "fresh" and a brief that names `handoff.md` and has it ask first what was still open,
  and this one ends as a spawner. When the app refuses the start, as it does over Remote Control in
  a session that another session started, the reply gives the prompt to paste instead, in a `text`
  block, and links a session the user opened themselves to paste it in. After a no the offer comes
  again the next day at the earliest. A `gm` session makes no such offer, since it is never a
  spawner.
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

## After two failed tries

- When two fixes for the same fault have failed, the session starts one agent that looks for the
  cause afresh before any third fix, since the session's own theory has already missed twice. The
  agent runs on the model and effort of the fault's row, once for each fault, and while the pace is
  `tight` it is asked about first, as Stepping down says.
- Its brief gives the symptoms in the user's words, the error text and logs as they came, the steps
  that reproduce the fault, and the folder and tools to look with. It leaves out what the session
  worked out: the cause it suspected, the fixes it tried and what it ruled out. Where a failed fix
  is still in the code, the agent gets a copy from before it, such as a worktree of the commit
  before the first one.
- The agent changes nothing outside a copy of its own. It returns the cause it found, the code path,
  log line or test run that shows it, what it assumed and what it is unsure of.
- The session then sets that cause beside its own and runs a test that tells the two apart before it
  builds the third fix. Two answers that agree prove nothing by themselves, since both can rest on
  one assumption. The reply says what the agent found, which cause the test backed and what was
  fixed.
- A task that shows itself hard only after it began is offered a move up, never moved without a
  question. When a session on Opus 5.5 or a cheaper model has the context it needs and still got a
  task wrong twice, the reply that reports the second failure offers a session on Opus 5.6 at xhigh
  for it: the strongest pick on software, 57.6 on FrontierCode 2.0 against 44.7 for Opus 5.5 at
  xhigh, for 60% of the cost per task. For a fault the fresh look above comes first, and the offer
  only when it did not settle the cause. A session already on that model has no stronger one to
  offer and says so. The offer comes once a task, on that model and effort also while the pace is
  `tight`, and on yes the task goes there as a fork, as the bullet on moving a task up says.

## Stepping down

- Before a session moves a task up or starts any work, such as a subagent, a workflow agent or a
  session, it reads the plan's limits with `get_usage`, once a task, after the start and detach
  that a yes to an offer of a session makes first, and pipes the result as it came to
  `~/.claude/skills/models/pace.sh`, which prints what the 5-hour limit and each weekly limit is
  on pace for, and a verdict. On `fits` or `unknown` the move is made and the work runs on its
  row. A task that stays where it is typed and starts no work needs no read.
- On `tight` no task moves up without the user's yes and no work starts on Fable 5.2. A task the
  pace keeps off its row is asked about before any step of it, and the turn ends with that question:
  the next-step box asks whether to move the task to its row's model and effort, and the reply gives
  what `pace.sh` printed for the limit that binds. Its first button, which Cmd+Enter presses, starts
  the fork on the task's row, as the bullet on moving a task up says. Its second runs the task on
  the second rung of its line below, with the limits in mind: here on this session's model and
  effort for software, where Opus 5.5 at xhigh scores 12.9 points under its row, and in a subagent
  on that rung for research and chart reading.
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
  session, is offered on its row and on the second rung of its line: Opus 5.6 at high for each row
  on Opus 5.6, and Opus 5.6 at xhigh for the row on Opus 5.5. The Sonnet and Haiku rows stay as they
  are. No such work starts before the user picks: the turn ends with a question in the next-step box
  that names both picks in full, its first button, which Cmd+Enter presses, starting the work on the
  model and effort of its row, the pick when the 5-hour and weekly limits are left out of the count,
  and its second on that rung, with the limits in mind. The reply gives what `pace.sh` printed for
  the limit that binds, and an offer to start a session asks the same way. The brief of a session
  started on such a rung says the user picked its model and effort for the pace, so that session
  keeps them and moves no task up.
- A prompt in this conversation that says usage does not matter for the work, such as "I don't care
  about usage", or a yes to working until a limit is full, already picks the row over the cheaper
  rung, and is the yes this section wants for a move up on `tight`. That work starts at once on its
  row's model and effort, with no question about the limits, and the reply names both and gives what
  `pace.sh` printed for the limit that binds. The words hold only for the work they were said about:
  any other work is still asked about.
- A reply that offers a session reads the limits again first, with `get_usage` and `pace.sh`,
  unless the session read them in the last 10 minutes, and a figure or time the offer or the brief
  gives for a limit is quoted from that read. When it has the 5-hour limit within 5 points of full,
  the question gives the reset time `pace.sh` printed and names the model and effort the task takes
  in the new window: its row's, or its rung's when a weekly limit is tight too. Its first button
  starts the task at that reset and its second starts it now, on the rung. The reply says that the
  sidebar rows the user keeps under More show while that start waits. On the first, the turn makes a
  one-time task under Scheduled for a minute after the reset in place of `start_session`.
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
| Software | Opus 5.6 xhigh 57.6, $3.12, 22%. Opus 5.6 low 56.2, $1.28, 9%. Opus 5.6 medium 56.0, $1.35, 10%. Opus 5.6 high 55.7, $1.82, 13%. Sonnet 5.6 xhigh 52.1, $1.61, 11%. Fable 5.2 xhigh 50.2, $14.19, 100%. Sonnet 5.6 high 49.5, $0.96, 7%. Sonnet 5.6 medium 46.6, $0.59, 4%. Fable 5.2 high 46.2, $6.72, 47%. Opus 5.5 xhigh 44.7, $5.18, 37%. Fable 5.2 medium 38.8, $2.48, 17%. Opus 5.5 high 36.3, $2.42, 17%. Opus 5.5 medium 31.4, $1.70, 12% | FrontierCode 2.0 |
| Research | Opus 5.6 xhigh 74.3, $17.0, 45%. Fable 5.2 xhigh 74.0, $37.5, 100%. Opus 5.6 high 72.5, $10.8, 29%. Fable 5.2 high 71.6, $28.5, 76%. Opus 5.6 medium 70.4, $7.6, 20%. Opus 5.6 low 70.0, $7.0, 19%. Opus 5.5 xhigh 66.5, $26.6, 71%. Fable 5.2 medium 66.2, $14.2, 38%. Fable 5.2 low 63.3, $11.5, 31%. Opus 5.5 high 62.5, $16.0, 43%. Opus 5.5 medium 58.6, $11.1, 30% | WANDR, soft F1, read off the system card's chart |
| Charts, figures and screenshots | Opus 5.6 high 79.4, $0.025, 16%. Opus 5.6 xhigh 79.0, $0.031, 19%. Opus 5.6 medium 78.4, $0.022, 14%. Opus 5.6 low 77.4, $0.021, 13%. Fable 5.2 xhigh 71.4, $0.159, 100%. Fable 5.2 high 69.8, $0.073, 46%. Fable 5.2 medium 66.4, $0.046, 29%. Fable 5.2 low 64.2, $0.035, 22%. Opus 5.5 xhigh 62.4, $0.082, 52%. Opus 5.5 high 59.2, $0.034, 22%. Opus 5.5 medium 59.0, $0.029, 18% | Chartography without tools, read off the system card's chart |
| Everything else | Opus 5.6 xhigh 62, $3.95, 22%. Opus 5.6 high 61, $2.54, 14%. Opus 5.6 low 59, $1.69, 9%. Opus 5.6 medium 59, $1.91, 10%. Fable 5.2 xhigh 59, $18.26, 100%. Fable 5.2 high 58, $11, 60%. Sonnet 5.6 xhigh 57, $3.11, 17%. Sonnet 5.6 high 54, $1.61, 9%. Fable 5.2 medium 54, $4.61, 25%. Opus 5.5 xhigh 54, $7.40, 41%. Fable 5.2 low 51, $3.74, 20%. Sonnet 5.6 medium 49, $0.85, 5%. Opus 5.5 high 48, $4.17, 23%. Opus 5.5 medium 45, $2.91, 16% | AA Intelligence Index v5.1 |
| Everything else | Opus 5.6 xhigh 86.7, $0.40, 15%. Fable 5.2 xhigh 86.3, $2.71, 100%. Opus 5.6 low 85.1, $0.13, 5%. Opus 5.6 high 85.0, $0.24, 9%. Fable 5.2 high 84.8, $1.23, 45%. Opus 5.6 medium 84.7, $0.16, 6%. Sonnet 5.6 xhigh 82.0, $0.20, 8%. Fable 5.2 medium 80.1, $0.43, 16%. Opus 5.5 xhigh 79.8, $1.39, 51%. Fable 5.2 low 79.5, $0.36, 13%. Sonnet 5.6 high 79.0, $0.10, 4%. Sonnet 5.6 medium 75.4, $0.06, 2%. Opus 5.5 high 75.0, $0.54, 20%. Opus 5.5 medium 71.4, $0.35, 13% | Humanity's Last Exam Diamond with tools, costs read off the system card's chart, web search fees left out |

The second table gives Sonnet 5.5 beside Opus 5.5 from the Sonnet 5.5 launch page, whose charts
leave out Fable 5.2, with each cost per task as a share of Opus 5.5 at xhigh.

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
the system card of both, 21 December 2026, sections 8.11.1, 8.11.2 and 8.13.1,
[www.anthropic.com/document/claude-opus-5-6-sonnet-5-6-system-card](https://www.anthropic.com/document/claude-opus-5-6-sonnet-5-6-system-card),
the GDPval-AA and AA-Briefcase leaderboards of Artificial Analysis, read on 31 December 2026,
[https://artificialanalysis.ai/evaluations/gdpval-aa](https://artificialanalysis.ai/evaluations/gdpval-aa),
[https://artificialanalysis.ai/evaluations/aa-briefcase](https://artificialanalysis.ai/evaluations/aa-briefcase),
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
