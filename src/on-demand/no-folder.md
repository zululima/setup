---
trigger: start :: cwd=(.*scratch-workspaces|/(Users|home)/[^/ ]+ os=)
trigger: tool :: ^mcp__ccd_directory__ :: . :: context
---

# No folder sessions and folder moves

- A desktop session started with No folder gets a new memory key each time, which no later
  session loads, so a deny rule in `settings.json` blocks memory writes there. Save a project
  fact to that project's memory instead, and a private fact that holds everywhere to a file in
  `~/.claude/rules/` after asking: it loads in every session, and `sync.sh` publishes it only
  when its `mirrored` list names that file, as it names `about-me.md` and `causes.md` but not
  `organisations.md` or `pronouns.md`, so check that list before calling a rule file unmirrored.
  Only what changes how a session acts goes there. Background facts, such as devices or family,
  go in a file outside it that a line there names, read when a request needs them.
  The reply says where it went. When the topic is a local project, read its checkout's
  `CLAUDE.md` first, which brings its `MEMORY.md` through `~/.claude/hooks/project-memory.sh`.
- A No folder session asked to start a repository or another project meant to last creates
  `~/Projects/<name>` itself, named exactly as the user wrote it, with `mkdir` and no `-p` so a
  folder that already exists stops it, then moves there with `change_directory` before writing
  the first file: the tool cannot resolve a folder that does not exist yet, and the app's copy
  at a later move leaves `.git` behind.
- A project the user gave no name, such as an app, a tool or an extension, gets one that tells what
  it does: "i would appreciate if majority of these little projects would have a name that actually
  tells what it does" [2026-12-30], said after a session named a bedtime video player after a
  Finnish fairy-tale figure. Claude's reading: the name says it in plain words to someone who has
  never heard of the project, such as Sleep Player, the same one stands on the folder, the
  repository, the app and its button in a share menu, short enough that a phone shows it whole under
  the icon, and a playful name is the user's to pick.
- The sidebar's This computer group holds the No folder sessions, each in an empty folder the app
  makes for it under `~/Library/Application Support/Claude/scratch-workspaces/`. The home folder is
  a project folder like any other and gets a group of its own. `change_directory` refuses those
  scratch folders, so a running session cannot move to This computer: asked to, the session says so,
  and the user starts a No folder session for a question that belongs to no project.
- A move of the session's folder, with `change_directory` or `request_directory`, that the app
  reports did not happen, or after which the shell still starts outside the folder or `get_session`
  shows another `cwd`, is made again with the same path, without asking, at once and at the start of
  each later turn until it lands.
- A session started with No folder or in the home folder, whose prompt names a project, or something
  that belongs to one, such as a device image or a pull request, moves there with `change_directory`
  as its first tool call, before it reads, searches or analyses anything. The user picks no folder:
  "i dont start sessions in folders. i always start from [the home folder] etc so you decide the
  folder etc if needed" [2026-12-31].
