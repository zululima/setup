# The usage mod

Part of the `mirror` skill, whose `SKILL.md` says before which step to read this file.

## The usage mod

- The `usage` mod in `~/.claude/mods/session-usage`, which `CLAUDE_CODE_PLUGIN_DIRS` in
  `settings.json` loads in every session and `CLAUDE_CODE_PLUGIN_DIR_WATCH` reloads on every edit,
  keeps a status line under the prompt: a circle and how much of the plan's weekly limit is used,
  before it a keycap five emoji with the same for the 5-hour limit on a plan that has one, and
  after it an open book emoji with the same for the weekly limit of Fable on a plan whose usage
  card shows one, each until it resets. The circle is blue, yellow from 75% and red from 90%, where
  the app's usage bars turn those two colours, and Fable's shows only once it is yellow or red, the
  book standing alone before that. Before them stand a cookie emoji and the minutes left
  of a sign-in in the session's Chrome tabs while one lasts. The limits come from what a turn's
  responses report and from the app's usage card, which one session of the machine asks once a
  minute and which alone gives the Fable limit, and every session keeps them in
  `~/.claude/plan-limits.json` beside what `hooks/plan-limits.sh` writes from a terminal's status
  line, a window giving way only to the same window further along or to a later one, or to a usage
  card figure over 10 points under it, which an early reset gives. That script leaves the Fable
  limit on file as it finds it and prints it after its own two. The session that asked the card also
  names a section of the app's sidebar with the two weekly figures, as in `Week 97%, Fable 32%`,
  since the new session screen gives a mod no place while no folder is picked. The app keeps
  sections in the account, so every machine shows and names the same one: at each change of a figure
  the mod looks the section up by its name, deletes any further empty one named so, which two
  machines can add before the account brings them each other's, and keeps the one with the lowest
  id. With none it adds one. The first time on a machine it ticks the sidebar's Show box for empty
  groups, since the app hides an empty section after a restart without it. The last name it gave
  stands in `~/.claude/usage-next/heading.json`, per machine. A section the user deletes stays gone
  until that file is deleted on a machine. Each session of the app files itself in that section, so
  the chats stand under the figures and not under the app's Recents: its own mod asks every 5
  seconds, until a section holds the session, for its row and then moves it with `move_sessions` and
  `self`, which needs no approval. A pinned or nested session, a side chat and one the user filed in
  another section stay where they are. So does one the user takes out of the section, since the
  mod's store keeps under `section:<transcript id>` the section that held it last, until that section
  is gone. A session whose process has ended files itself when it next starts. One that Remote
  Control started has no record in the app and no such tool, so no mod files it. The account shares
  the section, but which sessions stand in it each machine keeps to itself, in
  `claude_desktop_config.json`, so a session filed on one machine still stands under Recents in the
  other's sidebar, and `move_sessions` takes no row of another machine's session. The mod shows the
  tasks pane each time a window starts to show the session, from Claude's `show_pane` with `tasks`
  to its `close_pane`, reading the app's layout every 5 seconds meanwhile, and closes it on the
  first such read that finds a window showing the session after a `close_pane` that none showed. It
  also starts the title of each open session in the app with the machine's emoji from `MACHINES` in
  `hooks/register.ts`, a penguin on Linux and a red apple on macOS, since Remote Control lists the
  sessions of both machines together, then a fire emoji and the minutes its prompt cache stays warm,
  renamed as they count down, an alarm clock in the last minute, or an ice cube once it is cold with the hours since
  the session was last used, as in `🧊 14h`, renamed once an hour. The app compares titles by name
  and the numbers in them by value, so a sidebar sorted by name lists warm sessions from the soonest
  to go cold, then cold ones from the last used, and days would break that order. The hours come
  from `lastActivityAt` in the app's record of the session, which no rename moves, and a record
  without it gets the ice cube alone. The app writes each rename into the session's transcript too,
  so a script that asks when a session was last used reads the times in the transcript, never when
  the file changed. The title starts with a gear emoji instead while the session's last turn ended
  with background work in flight, which the `Stop` hook's input lists, or between its turns while a
  job it added to a queue outside the session waits or runs, which the queue marks in `usage-queued`
  with the session's id and the path of the job's file, and never for a session it started. A rename
  keeps the mark, and a title the user set by hand gets none. Each session's own mod marks its title
  and keeps `usage-waiting/<session id>.live` fresh while it runs, and the other sessions leave a
  title alone while that file is under a minute old, since two that read a transcript at different
  times would write over each other's marks. A mark the app declines for another session is tried
  again after 10 minutes. After any other call that failed, each for the session's own title among
  them, the wait doubles from 10 seconds to 10 minutes. Claude's rename of a session ends its wait,
  and a turn's start that of the session's own title. Each failed call for a session's own title
  stands with its time and reason in `~/.claude/usage-log/failed-titles.log`, the newest 200 of each
  machine, since one that Claude Code turns away before it reaches the app is in no other log. A
  record in a folder whose name ends in `-hidden`, one taken out of the app's list, gets no mark,
  since the app cannot rename it. A turn counts as warm for its first minute, before its prompt is
  read from the transcript, and one that waits past the cache's end, as for the user's answer, gets
  the ice cube. It refuses a rename to a title longer than the sidebar shows less 4 for the minutes
  or hours and 3 for the machine's emoji, `floor((width - 112) / 7) - 7` characters, `- 4` on a
  system that `MACHINES` gives no emoji, and never under 16, from `bootFrameLayout.sidebarWidth` in
  the app's `config.json`, which the user drags per machine. It holds none over 26 on any machine,
  `MOST_TITLE`, which the Mac's sidebar of 346 px shows, since each app lists the other machine's
  sessions too. It ends the descriptions of `set_session_title`, `start_session` and
  `hand_off_to_session` with that number, read again after each compaction.
- A session that Remote Control started, such as from the phone, has no record in the app, so only
  its own mod marks its title, through `get_session` and `set_session_title` of its
  `claude-code-remote` server: a phone emoji, then the machine's and the same fire, alarm clock,
  ice cube or gear as the others, as in `📱 🐧 🔥 59m Food portions`, the ice cube with no hours, which
  would stop counting once the session's process ends. The mod knows such a session by
  `CLAUDE_CODE_ENVIRONMENT_KIND=bridge` in its environment. One that `phone-sessions` reopened in
  tmux has no such server, and a `/rename`, by hand or through `$.command.run`, leaves two lines in
  the chat and a note to the model each time, so the mod leaves it alone and `phone-sessions` gives
  its title the phone and the machine once, as in `📱 🐧 Food portions`. Moved to the app with
  `/desktop`, such a session brings that title along, so from the title of a session with a record
  in the app the mod drops a phone and a machine that no state follows. The first mark waits 30
  seconds after the start, so a title made from the first prompt can come first, and a session with
  no title gets none. The title is read again before each change and once a minute while the cache
  is warm, since the phone can rename it too. After a call that failed or gave no title the mod
  waits a minute, then twice as long each time up to 10, until a turn starts. A rename Claude makes
  holds the title passes from `tool.run`, which comes after the permission prompt, never from
  `tool.call`. A session whose process ends while warm keeps its last minutes, since Claude Code has
  closed its MCP servers by `session.end`. A server named `claude-code-remote` in an MCP config is
  not loaded, so a dry run gives a copy of the mod another name for it.
- The mod also closes a tasks pane Claude left shown. When a turn ends with no background work in
  flight, the `Stop` hook `usage-waiting.sh` writes `close` into `~/.claude/usage-tasks/<transcript
  id>`, which the mod reads every 5 seconds and empties, closing the pane then or once a window
  shows the session.
- The mod opens the Terminal pane once in each session of the desktop app, the first time a window
  shows the session, old ones included, since the app opens a pane only then. It reads the layout
  every 5 seconds until it has, waits while Claude shows the tasks pane, and leaves a side chat and
  a pane that is open already alone. A mark in the mod's store, `terminal:<transcript id>`, keeps a
  pane the user closed from coming back after a reload or a restart.
- On the Mac the mod puts the Terminal pane under the other side panes, as VS Code has it, since no
  tool and no menu of the app gives that place. While a window shows the session and the Terminal
  and another side pane are both open, it runs `split-terminal.sh` with the session's title every 5
  seconds until the script leaves with anything but 4, which means not now. The app itself opens
  each later pane above the Terminal. Once the last pane above it has closed, the app opens the next
  one beside the Terminal, so that pair is dragged again. A mark in the mod's store,
  `terminal-placed:<transcript id>`, leaves a place the user picks by hand alone until then. A side
  chat, a hidden side panel and a pane in a window of its own are left as they are. The script
  builds `split-terminal.swift` into `~/.cache/claude-builds` on its first run and after each change
  to it. The program drags the tab with the real pointer, since events sent to the app alone move
  nothing, and puts the pointer and the typing cursor back. It drags only while the app is in front
  with that session, nobody has used the mouse or keyboard for 2 seconds and nothing lies over the
  tab. It reads the panes first, which takes 2 to 4 seconds, and then waits up to 40 seconds for
  that pause, so any pause of 2 seconds is enough. In a panel too narrow for all its tabs, the
  Terminal's stands in the More tabs menu, and the program picks it there first. A drag the user's
  mouse interrupts is let go and not tried again for that pair. One that moved nothing or landed
  elsewhere, which is undone, is the last until the mod loads again. Each drag leaves a line in
  `~/Library/Logs/split-terminal.log`. It needs the accessibility access macOS gives the Claude app.
- The mod switches a session's model and effort once the turn it is in ends, so that turn finishes
  on the model it started on. `/switch opus xhigh`, typed in any session even while it works, or
  Claude's `switch_model` tool, `mcp__usage__switch_model`, writes the request to
  `~/.claude/model-switch/<transcript id>.json`. That session's own mod applies it when its turn
  ends, before its next turn's first request, or within 10 seconds while it is idle, through the
  app's `set_session_model` and `set_session_effort` with `self` in the desktop app, which keeps
  the app's model menu right, and through `/model` and `/effort` elsewhere. An alias the app
  refuses goes to the newest id its refusal names that holds the alias. The file sync carries the
  request to the other machine, so a session there is switched by its transcript id, the name of
  its `.jsonl` under `~/.claude/projects`, and what the app answered lands in
  `~/.claude/model-switch/done/`. A switch wakes no session: the new model writes the context
  again at the next prompt.
- The mod also has every open session follow the `ultracode` key of `~/.claude/settings.json`, which
  Claude Code itself reads only as a session starts. Within 10 seconds of a change while the session
  is idle, or once its turn ends, the mod runs `/effort ultracode` or `/effort ultracode off` in it
  and keeps the value it followed, with the answer, in `~/.claude/model-switch/ultracode/<transcript
  id>`. So `/effort ultracode off` typed in one session holds there until the key changes again. As
  the session's process starts, the mod only notes the value, since Claude Code has just read it. The
  desktop app takes a command a mod runs for a prompt from another device, and with Remote Control on
  such a session gets no next-step box until the user types in it, as
  `~/.claude/on-demand/missing-box-remote.md` says.
- The desktop app cuts the line at about 40 characters, so it stays within that, and no hook adds
  it to the transcript as a notice.
- One `usage.sh` at a time reads the transcripts on a machine, for every open session together.
  `--status`, `--next`, `--titles` and `--index` hold the lock on `~/.claude/usage-next/lock`,
  through `lockf` on macOS and `flock` on Linux, until the last program they started has ended. One
  that finds it held sleeps until it is free, for three seconds at most, and then exits 75 with no
  output, and a list run that waited takes the list made meanwhile. A lock file older than five
  minutes is deleted, so a run that hangs loses it. The mod starts no run while its own last one
  goes, stops one after two minutes, takes 75 to mean that what it had still holds, and asks again
  at its next 5-second beat. A session start waits three seconds at most for its first reads, the
  end of a turn half a second for its run, and a rename five seconds for the titles it may not
  repeat. `usage-next/shared/` holds the last list each mode printed under the second its run
  started, and a session takes a list from there in place of a run when the list is newer than the
  news the session waits for: a prompt or an answer, once it is 2 seconds old and so in the
  transcript.
- `--next` and `--status` read a transcript on from where the last run stopped, since a long one
  passes 100 MB. The file in `usage-next/` named after the transcript holds how far that is and what
  the script keeps from the part before, and a transcript that shrank or changed there is read from
  its start. Both modes name a transcript by its own folder, never by the links the Linux machine
  has to each folder, since another path starts the read over too. The file also holds the script's
  checksum, so after any edit of `usage.sh` the next run reads each transcript of the last hour
  whole once, 8 MB at a time, and exits 75 after 20 seconds for the next run to go on with. The
  checks named `usage.sh` in the checkout's `src/test/hooks/checks.mjs` compare such a read with a
  whole one, and hold the lock against a run that is killed or hangs.
- The mod and its scripts run on macOS and on Linux alike. The app keeps its session records in
  `~/Library/Application Support/Claude` on macOS and in `~/.config/Claude` on Linux, and every
  path to them tries both. Every shell call works with the BSD and the GNU tools: GNU `stat -c`
  before BSD `stat -f`, `date -d @<seconds>` after `date -r`, `pgrep` without `-q`, and Chrome
  matched as `Google Chrome`, `chrome` or `chromium`. A change to the mod is run on this machine
  against the live sessions before it is committed, not only through `claude plugin test`, whose
  mocks never run the scripts.
