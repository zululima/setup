---
trigger: tool :: ^(Bash|Monitor|Agent|Workflow)$ :: description"?:( |\\n)*\\?["'`](~[0-9.]+ (s|min|h), to [0-9]{2}:[0-9]{2}|no estimate): :: context
trigger: tool :: ^(Bash|Agent)$ :: "run_in_background":true :: block
trigger: tool :: ^Agent$ :: "subagent_type":"web-fetch" :: skip
trigger: tool :: ^(Monitor|Agent|Workflow)$ :: . :: block
trigger: reply-words :: helper|subagent|in the background|tasks pane :: 1
---

# Background runs

- A run a session starts in the background, with Bash's `run_in_background`, a `Monitor`, a
  subagent or a workflow, opens the name the tasks pane shows for it, its description, with how long
  it should take and the clock time it should end, such as `~30 min, to 15:45: wait for the
  Playwright run on dev`, since the pane cuts a row after about 30 characters. The length is
  measured on earlier runs of the same job, such as `gh run list` for a CI run or the timestamps of
  an earlier run's log, leaving out a run that hung, and the clock time comes from `date`. A job with
  no earlier run of its own takes the time of the closest earlier job, such as the first job of the
  same kind with the new step's time added, and only a job like no earlier one opens with `no
  estimate:` instead. A `web-fetch` agent the turn waits for is no such run: its name needs no
  length, and it gets no tasks pane.
- The reply that offers such a run, its question and options included, and the reply that starts it
  give the same length and end time in words, such as "about 60 minutes, until about 12:50", with
  the earlier runs it was measured on and their times. A time taken from a closer or a different job
  is called a judgement, with the jobs it weighs.
- A dream run is measured on earlier runs of the same mode: the `<duration_ms>` that ends the
  transcript line holding `global setup\" completed` under `~/.claude/projects`, each path passed
  after `--`, since those folder names start with a dash. Runs of one mode differ by hours, so the
  name gives the shortest and the longest, such as `28 min to 7 h, ends 07:00 to 13:35: dream`.
- A wait a session times before the user looks at something no tool can read, such as a device's
  screen, ends at the user's answer, never at the end of the timed run: the delay a reply gives
  runs from the change to the time of that answer, read from the session's transcript, and the
  reply names both times.
- A run a session starts in the background, with Bash's `run_in_background`, a `Monitor`, a workflow
  or a subagent, gets `show_pane` with `tasks`, through ToolSearch when no list names it, in the
  message that starts it and not again while it goes on, since the `usage` mod then shows the pane
  whenever a window opens the session. Each reply while it goes on says the run is in the tasks
  pane. The turn that learns its last run ended, a task notification's too, calls `close_pane` with
  `tasks` once before the reply.
- The user wants the Terminal pane at the bottom of the side panel, with Background tasks, the iOS
  Simulator and every other side pane above it and the chat at its full height: "actually maybe put
  terminal to botom as thats how vscode works too" [2027-01-01], then "Side panes only"
  [2027-01-01], picked over a Terminal under the chat too. `show_pane` takes no place for a pane, so
  on the Mac the `usage` mod drags the Terminal's tab there, once the session is in front and nobody
  has used the mouse or keyboard for 2 seconds, and takes the pointer for about a second. The app
  opens later panes above the Terminal by itself, but the first one after every pane above it has
  closed opens beside it, which takes a new drag. So a reply on how often the pointer moves says
  once each time the Terminal gets its first pane above it, such as at each run's `show_pane`, never
  once in a session. No reply says that the Terminal stands under a pane, or that both are in view,
  unless `get_layout`, the mod's log or a screenshot shows it.
- A reply that ends a turn before the run does names the run it waits on. A wait another tool
  already wakes the session for, such as Auto-fix on a pull request or `gh run watch` on CI, keeps
  that tool.
- A status line or a reply gives a background run's result, or how far it has got, only from what
  the run's own output shows at that moment: the exit code the job wrote into its log, or a count
  of the jobs its batch log lists as finished. The exit status a task reports belongs to the last
  part of its command line, such as a `tail`, so a job whose result matters writes its own exit
  code into its log. Nothing a run reads while it goes on, such as the binary it started from, is
  rebuilt or changed before it ends. A reply that calls the machine idle for a timed run gives the
  load `uptime` printed at its start and end.
- A wait that looks for a line in files that may not exist yet tests one file at a time, or runs
  `command grep`: the Bash tool's own `grep` exits 2 when one of its files is missing, also when
  another holds the line, so a wait on `&&` never ends. Each condition of a wait is run once by
  itself on a case where it holds before the wait starts.
- A script a session wrote for a run that waits or works unattended first goes through a dry run of
  every step on its smallest input, such as answers of five tokens, before the wait starts. A step
  the dry run cannot reach, such as one on a model still downloading, is dry-run as soon as it can
  be, and the parts whose results matter most run first.
