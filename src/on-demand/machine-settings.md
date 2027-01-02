---
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: \.claude/settings(\.local)?\.json :: block
trigger: tool :: . :: settings(\.local)?\.json|managed-settings :: context
trigger: tool :: ^Bash$ :: plugin[[:space:]]+(install|enable|disable|uninstall)[[:space:]] :: context
trigger: tool :: ^mcp__ccd_(sidebar__(set_view|create_|rename_|delete_|move_)|settings__set_setting) :: . :: context
trigger: tool :: ^mcp__scheduled-tasks__create_scheduled_task$ :: . :: block
trigger: tool :: ^mcp__scheduled-tasks__update_scheduled_task$ :: "enabled":true :: block
---

# Settings and app state on the M5 Air and the CachyOS desktop

- One enabled task under Scheduled in the app brings Projects, Your library, Scheduled and Plugins
  back as sidebar rows in place of More, and pausing it takes them away again, seen on both
  machines: "same problem here now theres plugins, proejctse tc although i only have the scheduled i
  think" [2026-12-22], said on the M5 Air about one one-time task, after "omg no the plugins, your
  libarrty etc are here again :sob: just because i have one thing scheduled?" [2026-12-21] on the
  desktop. Claude's reading: work for later is a LaunchAgent on the M5 Air and a systemd user timer
  on the desktop, and a task is made or switched on only for what needs a Claude session in the app,
  such as the `models` skill's start at a limit reset, on the user's yes to a reply that says the
  rows come back until it is paused. A cloud routine may do the same, which is untested.
- The Claude desktop app's own state does not sync: "why hasnt the no folders rule synced here?"
  [2026-12-05], asked on the desktop about the sidebar's grouping, which a Mac session had set to
  none on 2026-12-02. Claude's reading: the app keeps its sidebar view, Code tab settings and
  hidden recent folders in its own storage, `~/Library/Application Support/Claude` on the M5 Air
  and `~/.config/Claude` on the desktop, which Syncthing does not carry. Account settings cross on
  their own, since both apps sign in to the personal Claude account, and so do the sections made in
  the sidebar, with their names. Which sessions stand in a section each machine keeps to itself, and
  no tool moves another machine's rows, which the user can drag. A session that changes the
  app's own state on one machine makes the same change on the other in that turn, through a prompt
  file as `~/.claude/on-demand/other-machine.md` says, unless the change is meant for that machine
  alone.
- The sidebar's Recents heading stays when no session is left under it: "ohhh i cant remove the
  recents folder. nvm undo this all" [2027-01-02], said after a session had moved every chat from
  Recents into a section of the user's. Claude's reading: before a session moves the last rows out
  of a part of the app that cannot be removed, it says that the empty part stays and asks whether
  the user still wants the move.
- A plugin switched on in the synced `settings.json` crosses as that line alone, since Syncthing
  leaves `~/.claude/plugins` out: "oops didnt work on mac" [2026-12-25], said after a reply called
  the plugin's command ready on the M5 Air from the next session there. Claude's reading: the first
  session started on the other machine fetches the plugin's files seconds after it begins, so a
  command of the plugin typed as that session's first message does not exist yet. A reply that
  gives such a command says to start one session on the other machine first, wait about ten seconds
  and type the command in a second new one, and calls the plugin ready there only once a transcript
  or a file from that machine shows it loaded.
- Claude Code on the CachyOS desktop signs in with the user's personal Claude account: "bruh lets
  not do that to the cachyos desktop because that claude uses my personal claude account"
  [2026-11-23], said after a session put the feedback switches that the employer's rule on AI tools
  calls for into the synced `~/.claude/settings.json`. Claude's reading: a setting meant for work,
  or for one of the two machines, goes where only that machine reads it, such as
  `/Library/Application Support/ClaudeCode/managed-settings.json` on the M5 Air, and never into a
  file under `~/.claude`. Dream runs on the desktop read work all the same: "just let my personal
  account read everything" [2026-12-15], said after a reply explained that a desktop run left the
  Mac's sessions for the Mac's runs because of this account, then "read everything and close down as
  much as you can in the privacy section" [2026-12-15], which picked that over the hold. So
  `~/.claude/dream/work-hosts.txt` lists both machines.
