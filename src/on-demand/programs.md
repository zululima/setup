---
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: "file_path":"(/Users|/home)/[^/"]+/(bin|Misc/bin|\.local/bin|Library/LaunchAgents|\.config/systemd/user|\.config/autostart)/ :: block
trigger: tool :: ^Bash$ :: (>|(^|[^[:alnum:]_.-])(tee|cp|mv|install|ln)[[:space:]][^|;&<>]*[[:space:]])[[:space:]]*(~|\$HOME|/Users/[^/]+|/home/[^/]+)/(bin|Misc/bin|\.local/bin|Library/LaunchAgents|\.config/systemd/user|\.config/autostart)(/[^[:space:]|;&<"]*)?[[:space:]]*([|;&<"]|\\n|$)|systemctl[[:space:]]+--user[[:space:]]+(enable|disable) :: block
trigger: tool :: ^(Write|Edit|MultiEdit|Bash)$ :: (~|\$HOME|/Users/[^/]+|/home/[^/]+)/(bin|Misc/bin|\.local/bin)/|Library/LaunchAgents|\.config/systemd/user|\.config/autostart|programs\.txt :: context
trigger: tool :: ^Bash$ :: display notification|terminal-notifier|notify-send|kdialog --passivepopup :: block
trigger: tool :: ^PushNotification$ :: . :: context
trigger: tool :: ^Bash$ :: mkdir[^|;&"]*Projects/|git([[:space:]]+-C[[:space:]]+[^[:space:]"]+)?[[:space:]]+init([[:space:]"]|$) :: context
trigger: prompt :: myhelp|notif|ilmoitu|launchagent|systemd
trigger: tool :: ^Write$ :: "file_path":"[^"]*(\.py|/manifest\.json|/index\.html)" :: context
trigger: prompt :: python
trigger: prompt :: new tool|uusi (työkalu|sovellus)|(make|build|create|write|tee|tehdä|rakenna|koodaa)[^.?!]{0,30}(tool|app|script|extension|web ?site|työkalu|sovellus|skripti|ohjelma|laajennus|sivusto|verkkosivu)
trigger: prompt :: (replace|swap|korvaa|vaihda)[^.?!]{1,40}(with|for|to|tilalle)|(switch|migrate|move) (away )?from|alternative to|instead of (the )?(app|client|program)
trigger: prompt :: installer|asennuspaket|notari[sz]|(^|[^[:alpha:]])(dmg|msi|exe|apk|appimage)([^[:alpha:]]|$)|lock ?screen|screen (is )?locked|lukitusnäy|lukittu
---

# Programs made for the user

Where the user's list of programs lives, the command that prints it and the notifiers they keep
are in `~/.claude/about-me/programs.md`, a private file.

- A session that makes a program for the user, a command or one that runs on its own, such as a
  script in `~/bin` or `~/.local/bin`, a LaunchAgent, a systemd user unit or an autostart entry,
  adds its line to that list in the same turn, in the format the list's head gives, and changes or
  removes the line when it changes or removes the program.
- Anything a session builds that its platform shows with an icon, such as a browser extension in
  each browser's manifest or an app, carries that icon from its first build, since a signed or
  published build gains one only through a new release.
- A website or app a session makes for the user has a favicon and a picture for shared links from
  its first version: "would be nice if the kirje and vakooja would have favicons (do this for
  websites and apps i make in the future too) and also the facebook thingy that makes a graphics
  when shared via link" [2026-12-24]. Claude's reading: each page names a PNG favicon beside any SVG
  one, since Safari shows SVG favicons only from version 26, an `apple-touch-icon`, and the tags
  `og:title`, `og:description` and `og:image`, with `twitter:card` set to `summary_large_image`. The
  picture is 1200x630, at an absolute address, and a script in the repository draws it from the real
  app. `og:url` stays out where a shared link carries something after its `#`, such as a game code.
  An app with no web address gets its icon alone. Once the site is published, the session fetches
  the icon, the picture and the tags from the live address before the reply.
- A file the user has to pick in a file dialog, such as a browser extension, goes in a folder they
  can see there, never under a hidden one such as `~/.claude`.
- A command or background job that changes something, such as turning lights on, checks a little
  later that it worked, tries again if it did not, and tells the user when it gives up.
- A service that acts at boot, login or shutdown waits for the network and any device it needs, and
  is called working only after a real boot, login or shutdown. Until then the reply says that this
  test has not been run.
- A program that reacts to an event, such as a lid opening or a call ending, responds to the event
  itself where the system reports it, with no polling or long delay. The session measures the time
  from a real event to its effect before it hands the program over.
- An automation that runs in the background is tested with the screen locked as well as unlocked, and
  through every order its events can come in, such as a pause before locking and a resume after it. A
  case left out is named as untested before the work is called done.
- An app meant for other people comes from the start as a signed installer or store package that
  opens without security warnings, on macOS signed and notarized. Installing and updating it needs no
  developer tools, and the proposal names what the signing takes.
- Before a program the user relies on is replaced, the session lists its privacy and safety
  settings, such as traffic bound to the VPN, carries them over and shows that they hold before the
  replacement runs.
- A part made for one game goes into that game's own repository, proposed first if missing. Any other
  small script goes into one the user has, such as the project it was made for or the setup
  repository, if one fits.
- A program of the user's own that a session makes, such as an app, a command, a browser extension
  or a watch face, and that fits no repository on the user's GitHub account, gets the question
  whether the session publishes it in one of its own. It comes in the next-step box of the first
  reply that hands over a working build, in the session that made it or in a later one that works on
  it. Publishing is its recommended answer, the first button, which Cmd+Enter presses, since what a session finds
  and builds for the user can help others too. The question names the public repository and each other place people get such a program from where one fits, such
  as Flathub or a browser's add-on store but never the AUR, with any personal detail that would go
  public with it, read from the code and from every commit's author, committer and message, such as
  an email address that none of the user's public repositories carries yet. On the yes the session
  publishes it as The repository section of the `pull-requests` skill says. A no goes into that project's memory with the user's words and date,
  and no later session asks about that program again. Work for an employer or a client, a change to
  someone else's project and the setup the `mirror` skill publishes get no such question.
- A command is checked in a shell with a clean environment before the reply calls it done, since
  the Bash tool inherits a PATH from the Claude app that a new terminal may lack: on a Mac with
  `env -i HOME=$HOME USER=$USER TERM=xterm-256color /bin/zsh -lic 'whence <name>'`, and with bash
  as the login shell with `env -i HOME=$HOME USER=$USER TERM=xterm-256color /bin/bash -lic 'type
  <name>'`.
- A program that another app starts, such as a browser extension's helper, is run the way that app
  starts it before a reply calls it working, with the user's real folders and the real clipboard,
  whose content the session puts back. On macOS that is a job of `launchctl submit`, removed with
  `launchctl remove` right after, since the Bash tool carries the Claude app's folder permissions
  and a test clipboard keeps a file that macOS drops from the real one. What the program left, such
  as that file, is read by another program, never taken from its own answer.
- A session adds a notifier of any kind, a command, hook, app setting or scheduled task, only when
  the user asks for one, and a request to stop notifications covers every source that posts one,
  each found and turned off in the same turn, never only the kind its examples name.
- A test or takeover that asks the user to keep off the computer, such as a lid kept shut, is
  started by the turn that asks for it as a background task that waits for the user's step, and
  that turn ends with the step, since the user reads only a turn's closing message. The session
  sends a `PushNotification` the moment the task no longer needs the computer, saying it is free,
  as in "lid test done, you can open the laptop", so the steps say to wait for that push and give
  no time. This is the exception to the rule in `~/.claude/CLAUDE.md` that no session waits in the
  background on a step the user takes by hand. The tool has no setting to keep a notification up:
  the phone keeps it on its lock screen until cleared.
- A program reaches the user's wish by no means that brings a change the wish did not name, such
  as a lock, a sleep, a sound or a window: "nooo it shouldnt lock right. it should go dark
  immediately though or 2s" [2026-12-18], said after a session made a shut lid black out an
  external screen by putting the displays to sleep, which locked the Mac, whenever no session was
  working. Claude's reading: when the only way the session finds brings such a change, the
  question before the build names it, and a reply that names it after the build asks nothing.
- A setting only the user's eye or ear can judge, such as the speed of a light effect, is picked by
  the user by key while it runs, never left at a tool's default: "they are off sync and too fast"
  [2026-12-23], said after a session set two RAM sticks to OpenRGB's rainbow at its default speed.
  Claude's reading: before an effect goes onto several devices, the session also reads in the
  tool's source or docs whether it keeps them in step, since that OpenRGB leaves the sync out on
  purpose.
- A tray icon a session makes leaves the system tray altogether while it has nothing to show: "i
  never put things there" [2026-12-28], said after a session that was asked not to show an icon
  while all was fine left it behind the tray's up arrow. Claude's reading: on Plasma a passive item
  still stands behind that arrow, so the program closes its item and adds it again when needed, and
  the session checks that the watcher's `RegisteredStatusNotifierItems` lists none in between.
- No Python: "also are we using python? i prefer we use rust etc." [2026-12-14], said after a
  session wrote a game mod's helpers for a Linux console in Python, then "oof literally anything
  but python its heavy, dynamicly typed and interpreted" [2026-12-14], which picked moving all of
  that mod's Python, its picture and install tools too. Claude's reading: a program a session
  writes for the user to keep, such as a service, a command-line tool, a helper on a device or a
  script a project's docs tell people to run, is written in Rust or another compiled, statically
  typed language, and a step that only runs other tools may be shell; one-liners and commands a
  session runs once are no such program. A question that offers to build such a program from someone
  else's code names the language that code is written in, read from its repository in that turn, and
  when it is Python offers a Rust version that keeps its rules first. Any other script file left for
  the user to run, on this machine or on another from a USB stick, is shell, never Python: "never
  give me python scripts when doing thing on shell. give me shell script" [2026-10-12].
