---
trigger: start :: os=Linux
trigger: prompt :: cachyos|syncthing|claude-prompts|other machine|other computer|pöytäkone|toinen kone|linux
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: \.claude/settings(\.local)?\.json :: block
trigger: tool :: . :: claude-prompts|settings(\.local)?\.json|managed-settings :: context
trigger: tool :: ^mcp__ccd_(sidebar__(set_view|create_|rename_|delete_|move_)|settings__set_setting) :: . :: context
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
  desktop yet. Claude's reading: a reply that finds files stuck there says in one line that the
  next hi on the desktop takes them up, writes no new prompt for them, and neither lists the
  greeting among the user's steps nor asks in any reply or next-step box whether it ran. The
  setup ran on the desktop on 2026-11-09 (`done/setup-spawner-report.md`).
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
  `pending/` until the desktop can run it, and the reply names its word, never a command.
- Prompts for Claude Code on the M5 Air go the other way through the same folder, as
  `~/Misc/claude-prompts/mac/<word>.md` written on the CachyOS desktop, never as a prompt to paste:
  "what. why not something more simple via syncthing like fix" [2026-11-13], said after a reply gave
  a five-part prompt to paste on the Mac. On the M5 Air, a prompt that names a file in
  `~/Misc/claude-prompts/mac/`, or is that file's word alone, is the user's prompt: move the file to
  `mac/started/`, run its text as if the user typed it, then move it to `mac/done/` with a
  `<word>-report.md` beside it. `mac/` keeps the file out of the desktop's own one-word lookup and
  its spawner. Starting the file is no step for the user to keep in mind: "nope.
  gm should notify of those for me not me remember" [2026-12-06], said after a desktop reply that
  moved two sessions to the Mac listed typing their words, and the steps one of them carried, as
  steps. Then "Yes, gm starts them" [2026-12-07], the answer to "Should gm start each waiting Mac
  prompt as its own session?", asked after "wait why isnt the [a session's name] session here from
  cachyos like i asked". So gm on the M5 Air starts a session for each file in `mac/`, as the gm
  skill's Prompt files line says, and so does any other prompt typed there, through the
  `prompt-inbox.sh` hook: "Kyllä, tee se" [2026-12-17], the answer to whether a check should start
  one at the next prompt. The reply that writes one names its word and what it does in a line,
  says the next prompt on the Mac starts it, and gives the prompt that starts it there at once,
  `run ~/Misc/claude-prompts/mac/<word>.md`, in a `text` block of its own, since that path loads
  this rule on the Mac where a bare word loads nothing: "also if there something like that you can
  just tell me the prompt for mac to get this going without hi or gm" [2026-12-13]. Neither it nor
  a later reply lists the word, that prompt or the steps the file carries among the user's steps or
  asks in its next-step box whether it ran. Work a reply recommends doing on the other
  machine is offered the same way: "well i cant tell you to start the build now can i now that im
  on linux or did you mean like "garmin" on mac claude code" [2026-11-29], said after a desktop
  reply recommended building a watch face on the M5 Air and ended with "tell me to start the
  build". Claude's reading: such a reply writes the file, or offers to, and names its word, and
  never offers to start that work in its own session.
- `~/.claude` is the same on the M5 Air and the CachyOS desktop: "make ALL my claude things sync to
  my cachyos so that they both have the same context always. like memories etc" [2026-11-09].
  Claude's reading: Syncthing folder `claude` carries every rule, memory note, skill, hook,
  transcript and draft both ways since `align.md` ran on the desktop on 2026-11-09, so a fact a
  session writes under `~/.claude` needs no prompt to reach the desktop; a prompt is for work done
  there. A file named `*.sync-conflict-*` under `~/.claude` is
  a copy both machines changed at once, and the `UserPromptSubmit` hook
  `~/.claude/hooks/sync-conflicts.sh` names each one: merge it into the file it is named after and
  delete it.
- No folder that Syncthing shares with the M5 Air, `~/.claude` among them, holds two names that
  differ only in case: "tää pitäis varmaan kirjata jotenkin ettei esim .cachyos tee tuollaisia"
  [2026-12-10], said after a Mac session trashed sync-conflict copies of five Linux kernel headers,
  such as `xt_MARK.h` beside `xt_mark.h`, from a 331 MB tree that a desktop session had unpacked
  into a drafts folder. The Mac's disk ignores case, so such a pair is one file there. Claude's
  reading: on the CachyOS desktop, or any machine whose disk tells case apart, a file tree that a
  tool unpacks, clones or builds, such as a package's files, kernel headers or a build's output,
  goes in `~/.cache/claude-builds/<task>/` in place of the drafts folder `~/.claude/CLAUDE.md`
  names, and the drafts folder keeps the work's own files, such as a patch, a script or a log.
  Before any other tree goes into a synced folder, the session lists its case pairs with
  `find <dir> | LC_ALL=C sort -f | uniq -di`, and a tree with one stays out too.
- The Claude desktop app's own state does not sync: "why hasnt the no folders rule synced here?"
  [2026-12-05], asked on the desktop about the sidebar's grouping, which a Mac session had set to
  none on 2026-12-02. Claude's reading: the app keeps its sidebar view, Code tab settings and
  hidden recent folders in its own storage, `~/Library/Application Support/Claude` on the M5 Air
  and `~/.config/Claude` on the desktop, which Syncthing does not carry, and the two apps sign in
  to different accounts, so account settings do not cross either. A session that changes such
  state on one machine makes the same change on the other in that turn, through a prompt file as
  above, unless the change is meant for that machine alone.
- Claude Code on the CachyOS desktop signs in with the user's personal Claude account: "bruh lets not
  do that to the cachyos desktop because that claude uses my personal claude account"
  [2026-11-23], said after a session put the feedback switches that the employer's rule on AI
  tools calls for into the synced `~/.claude/settings.json`. Claude's reading: a setting meant for
  work, or for one of the two machines, goes where only that machine reads it, such as
  `/Library/Application Support/ClaudeCode/managed-settings.json` on the M5 Air, and never into a
  file under `~/.claude`. Dream runs on the desktop read work all the same: "just let my personal
  account read everything" [2026-12-15], said after a reply explained that a desktop run left the
  Mac's sessions for the Mac's runs because of this account, then "read everything and close down
  as much as you can in the privacy section" [2026-12-15], which picked that over the hold. So
  `~/.claude/dream/work-hosts.txt` lists both machines.
- Work topics stay out of replies on the CachyOS desktop: "also dont mention my work stuff at my
  desktop pls" [2026-11-14], said after the closing reply of a desktop session about moving
  packages to Arch builds named the unmirrored commits and the two work PRs that still link
  an older commit. Claude's reading: in a session on the desktop, no reply, list of steps or
  next-step box names a work item, such as a pull request at work, unless that
  session's task is that work.
