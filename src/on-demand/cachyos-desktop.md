---
trigger: start :: os=Linux
---

# Every session on the CachyOS desktop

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
- Work topics stay out of replies on the CachyOS desktop: "also dont mention my work stuff at my
  desktop pls" [2026-11-14], said after the closing reply of a desktop session about moving
  packages to Arch builds named the unmirrored commits and the two work PRs that still link
  an older commit. Claude's reading: in a session on the desktop, no reply, list of steps or
  next-step box names a work item, such as a pull request at work, unless that
  session's task is that work.
- Work set for later or on repeat is a systemd user timer here, as `~/.claude/CLAUDE.md` says: "omg
  no the plugins, your libarrty etc are here again :sob: just because i have one thing scheduled?"
  [2026-12-21], said after a desktop session put a weekly check under Scheduled in the app, then
  "Yes, do both" [2026-12-22], which moved it to a timer. Claude's reading: one enabled task brings
  back every sidebar row the user keeps under More, and a cloud routine may, which is untested. The
  timer, in `~/.config/systemd/user` with `Persistent=true` where a late run still helps, writes a
  prompt into `~/Misc/claude-prompts/pending/`, as `claude-issue-recheck.timer` does, and a one-time
  timer's prompt ends by removing it. The reply says that a run shows only as a report in
  `~/Misc/claude-prompts/done/`.
- A setting in a desktop app is the session's to change, and only the sign-in is the user's: "pick
  the lossless yourself" [2026-12-25], said after three replies listed opening a music app, signing
  in and choosing its audio quality as the user's steps. Claude's reading: once the user has signed
  in, the session starts the app on a virtual screen, `Xvfb`, which opens no window on theirs,
  clicks there through the X test extension on that display alone, never with `ydotool`, which moves
  the user's own mouse, and reads the result from `import -silent -window root`. It does so only
  while the app is not already open, leaves what the user is playing or doing in it on another
  device alone, checks that the setting holds after the app has really quit and started again, and
  then closes the app and the virtual screen.
- No step a session runs makes a sound on the user's speakers that they did not ask for: "why the
  hell you beeping" [2027-01-02], said while a session's script photographed a Steam window about
  twice a second with ImageMagick's `import`, which rings the desktop's bell at every picture.
  Claude's reading: each `import` call, in a command or a script, has `-silent` as its first option,
  on a virtual screen too, and a loop that runs on the real desktop is first run once while
  `pactl subscribe` shows that it starts no new sound.
- A session never lists the methods of `org.kde.Shutdown` or `org.kde.LogoutPrompt` on the session
  bus, with `qdbus6` or with `busctl introspect`, `--auto-start=no` included: the lookup starts the
  program behind the name, and `plasma-shutdown`, behind the first, then stays until a logout. While
  it runs, Plasma's prompt for Restart, Shut Down and Log Out quits before it shows, so the user's
  click does nothing. Their methods are read from the source of `plasma-workspace` at the installed
  version, in `startkde/plasma-shutdown` and `logout-greeter`. Before a session looks up the methods
  of any other name on the bus that no program holds yet, it reads in the same way what starting
  that program does and whether it quits on its own, and it stops what its lookup started.
