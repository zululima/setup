---
trigger: start :: os=Linux
trigger: prompt :: cachyos|syncthing|claude-prompts|other machine|other computer|pöytäkone|toinen kone|linux
trigger: tool :: . :: claude-prompts :: context
---

# The M5 Air and the CachyOS desktop

- Prompts for Claude Code on the CachyOS desktop go in `~/Misc/claude-prompts/pending/<word>.md` on
  the M5 Air, the Syncthing folder `misc` shared with `cachyos-x8664`, and the desktop starts them
  by itself: "lets make it so that my cachyos instead just spawns a new session that has some
  things i should do on my cachyos based on my macos ok? since im not near my cachyos"
  [2026-11-09], replacing one typed word per file ("cant you just put those to some syncthing
  folder", 2026-11-07). Claude's reading: once `claude-prompts/setup-spawner.md` has run there, a
  systemd path unit starts one tmux session of Claude Code for each batch of new files; it moves
  each file to `started/`, then to `done/` with a `<word>-report.md` beside it, and a failed one
  stays in `started/`. A greeting such as hi on the desktop takes up every file left there, and so
  does a session that the day's first prompt there starts, as the Greeting section of the `cachyos`
  skill says: "couldnt this go with the hi" [2026-12-09], said
  after a reply offered a new prompt for four files stuck in `started/`, then "lol what ill say it
  when i get there" [2026-12-09], said after a next-step box asked whether they had said hi on the
  desktop yet. Claude's reading: a reply on the M5 Air that finds files stuck there says in one
  line that the next hi or prompt on the desktop takes them up, never the hi alone, writes no new
  prompt for them, and neither lists the greeting among the user's steps nor asks in any reply or
  next-step box whether it ran: "surely you meant next hi or prompt" [2026-12-29], said after a
  reply named only the next hi there.
  On the desktop a later prompt offers them: "holdup why didnt you propose the opencode prompt"
  [2026-12-21], said after a desktop session's replies, the last asking to archive it, had named
  neither `opencode.md`, stuck in `started/` on a sudo password, nor its stopped to-do session.
  Claude's reading: a prompt typed there, in any session but a to-do session, gets each file that
  no session runs offered in its reply's next-step box, and on the yes the session starts one whose
  prompt is hi, as the `prompt-inbox.sh` hook says. One session a day makes that offer: "you already
  asked for this" [2026-12-29], said after two sessions offered one file. The setup ran on the
  desktop on 2026-11-09 (`done/setup-spawner-report.md`).
  Since 2026-11-25 these sessions run without Remote Control: "i dont really need these
  notifications like i had nothing to do with remote on my phone" [2026-11-25], said about the
  iPhone's "Remote control enabled: cachyos to-dos" notifications from two of them. A later session
  reads `done/` for a desktop result before asking about it. A session whose files all reached
  `done/` ends itself: "make it so that those wont get listed again there permanently"
  [2026-11-13], said about three Remote Control rows left from finished runs, and its
  transcript stays out of the desktop app's Import offer: "dont store them in claude code cli
  importables cuz ill just click those imported here again" [2026-11-14], said about three such
  sessions the Import button had turned into sidebar rows; how both work is in
  `~/.claude/machine-setups.md`. A step for the desktop is such a file also while the
  desktop's Claude Code is at its usage limit: "??? what happened to the rule of not putting long
  stuff like that but syncing and givinf commands like restore" [2026-11-14], said after a reply
  gave a `python3` command with a script's path to type on the desktop, because the session that
  ran `sidebar.md` there had stopped at the usage limit. Claude's reading: the file waits in
  `pending/` until the desktop can run it, and the reply names its word, never a command. So is a
  step only the user can take there, such as a click in the desktop's Firefox: "dont ask me ... this
  is a mac session. send things like these to desktop" [2026-12-29]. Claude's reading: the file has
  a session there ask the user, and no reply on the M5 Air lists that step or asks whether it is
  done.
- Prompts for Claude Code on the M5 Air go the other way through the same folder, as
  `~/Misc/claude-prompts/mac/<word>.md` written on the CachyOS desktop, never as a prompt to paste:
  "what. why not something more simple via syncthing like fix" [2026-11-13], said after a reply gave
  a five-part prompt to paste on the Mac. On the M5 Air, a prompt that names a file in
  `~/Misc/claude-prompts/mac/`, or is that file's word alone, is the user's prompt: move the file to
  `mac/started/`, run its text as if the user typed it, then move it to `mac/done/` with a
  `<word>-report.md` beside it. `mac/` keeps the file out of the desktop's spawner. Starting the
  file is no step for the user to keep in mind: "nope. gm should notify of those for me not me
  remember" [2026-12-06], said after a desktop reply that moved two sessions to the Mac listed
  typing their words, and the steps one of them carried, as steps. Then "Yes, gm starts them"
  [2026-12-07], the answer to "Should gm start each waiting Mac prompt as its own session?", asked
  after "wait why isnt the [a session's name] session here from cachyos like i asked". So gm on the
  M5 Air starts a session for each file in `mac/`, as the Prompt files line of
  `~/.claude/skills/gm/next.md` says, and any other prompt typed there gets each file offered in its
  reply's next-step box, through the `prompt-inbox.sh` hook, and started on the yes: "you should
  offer to start sessions from the cachyos etc in the future" [2026-12-19], said after a reply gave
  two prompts to paste for files whose start auto mode had refused. The reply on the desktop that
  writes one names its word and what it does in a line, says the next prompt on the Mac offers it,
  and gives the prompt that starts it there at once, `run ~/Misc/claude-prompts/mac/<word>.md`, in a
  `text` block of its own, since that path loads this rule on the Mac where a bare word loads
  nothing: "also if there something like that you can just tell me the prompt for mac to get this
  going without hi or gm" [2026-12-13]. Neither it nor a later reply lists the word, that prompt or
  the steps the file carries among the user's steps or asks in its next-step box whether it ran,
  yet still asks a question: "no question prompt?" [2026-12-19]. Claude's reading: a choice the
  work waits on, or whether to archive. Work a reply recommends doing on the other machine is offered the same way: "well i cant tell you
  to start the build now can i now that im on linux or did you mean like "garmin" on mac claude
  code" [2026-11-29], said after a desktop reply recommended building a watch face on the M5 Air and
  ended with "tell me to start the build". Claude's reading: such a reply writes the file, or offers
  to, and names its word, and never offers to start that work in its own session.
- An idea the user drops on one machine is dropped on both: "yeah although i think we ditched [an
  idea] on cachyos. fix so that information sharing works next time" [2026-12-19], said after a
  reply on the M5 Air offered to start a prompt file whose idea the user had turned down with "Not
  now" [2026-12-19] in the desktop session that wrote the file, which took that for its own
  machine's part and left the file waiting. Claude's reading: a no to an idea, "not now" included,
  covers every prompt file written on it for either machine. The session that hears it withdraws
  each one in that turn: it moves the file from where it waits, `pending/`, `started/`, `mac/` or
  `mac/started/`, to the `done/` of that side, with a `<word>-report.md` that quotes the user's
  words with their date and says the file did not run, takes it off the open steps of any handoff
  note, and says so in a line of the reply, since moving the file back undoes it. Only an answer
  that says when the user wants it, such as "tomorrow", leaves the file waiting. Before a session
  offers, starts or runs a file, it reads what the user said of its idea after it was written: the
  `prompt-inbox.sh` hook lists, beside each file it names, what they typed since then in the session
  that wrote it and the question each prompt answered, and the `recall` skill finds later words in
  other sessions. A file whose idea was dropped is withdrawn the same way, and so is one whose offer
  gets a no.
- `~/.claude` is the same on the M5 Air and the CachyOS desktop: "make ALL my claude things sync to
  my cachyos so that they both have the same context always. like memories etc" [2026-11-09].
  Claude's reading: Syncthing folder `claude` carries every rule, memory note, skill, hook,
  transcript and draft both ways since `align.md` ran on the desktop on 2026-11-09, so a fact a
  session writes under `~/.claude` needs no prompt to reach the desktop; a prompt is for work done
  there. A change there crosses in one to four minutes, later than a prompt file, so a prompt that
  rests on a file just changed under `~/.claude` has its session wait for that file. A file named
  `*.sync-conflict-*` under `~/.claude` is a copy both machines changed at once, and the
  `UserPromptSubmit` hook `~/.claude/hooks/sync-conflicts.sh` names each one: merge it into the file
  it is named after and delete it.
- Four rules for every session on the desktop alone, on case pairs in synced folders, work topics,
  work set for later and settings in its apps, are in `~/.claude/on-demand/cachyos-desktop.md`,
  which loads at its start.
