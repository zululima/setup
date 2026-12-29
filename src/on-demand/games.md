---
trigger: tool :: ^Bash$ :: steam://|-applaunch|steam -shutdown|app-steam@|retroarch|dolphin|lutris|heroic|gamescope|waitforexitandrun|SteamAppId=|headless-start|pcsx2|ryujinx|cemu|duckstation|power_supply :: context
trigger: prompt :: steam|dualsense|controller|ohjain|rumble|vibrat|haptic|(^|[^[:alpha:]])(game|games|peli|pelit)([^[:alpha:]]|$)
trigger: tool :: ^Bash$ :: rumble|haptic|fftest|speaker-test|(^|[^[:alnum:]_.-])(afplay|paplay|aplay|pw-play)[[:space:]] :: block
trigger: tool :: ^Bash$ :: playerctl[^|;&]*[[:space:]](play|play-pause|next|previous|open)([^[:alpha:]]|$)|mpris.*[[:space:]](Play|PlayPause|Next|Previous|OpenUri)([^[:alpha:]]|$) :: block
---

# Games and apps started for a test

- A game or app a session starts for a test is closed by the session once the test is done and
  before the reply, also while the user is at the machine and pressed something in it for the
  test, unless the user says in that session that they want to keep playing or using it.
- A session that quits Steam, for a test or to edit a file Steam reads only at start, starts it
  again as a login does, with whatever the login starts beside it, such as an opener of the library
  and the friends list, so the windows the user had come back. `~/.claude/machine-setups.md` names
  that opener and its unit for each machine.
- Before each start of a game from Steam, through Steam or with Proton outside it, a session reads
  the last `Shared lock for app <id>` line for that game in `logs/librarysharing_log.txt` of the
  machine's Steam folder. A `changed` line whose current player is not the account that the file's
  `Loaded cached family info for account` line names means a family member is playing that copy,
  and the start sends them a stop notice. The session then starts nothing and asks the user first,
  naming that: "next tiem check that im not kicking anyone out of their steam family game"
  [2026-12-20], said after a session's off-screen start of Dead Space at 20:36 sent a family member
  who had played it since 20:14 such a notice, "seconds left 179".
- An app a session starts for a test with settings of its own, such as an emulator, gets its folder
  through the app's own option, such as PCSX2's `-datapath <folder>`, never through
  `XDG_CONFIG_HOME`, which `flatpak run --env` does not change for the app. Before the test goes
  on, the session reads from the app's own log which folder it used, and compares the checksums
  of the user's settings files with those it took before the start.
- A test that is to make no sound is shown to be silent on its first run, never only by the option
  that turns the sound off, since a newer version of the app can ignore an option by its old name.
  On Linux `pactl list sink-inputs` lists no stream of the app while the test runs. A muted stream
  there is no pass: the desktop remembers a mute by the app's name, so it can be the user's own
  choice, and it can mute the user's own copy of the app too. A run found to hold a stream is
  stopped then and there and repeated silent, never left to finish behind the mute, which can go at
  any moment.
- The user's own music or video player, such as Spotify, starts playing for a test only after the
  user says yes to that in the next-step box, since they see and steer it. It is silenced at the
  sound card, whose own mixer, such as `amixer`, shows the mute before Play, never by the player's
  volume, which Spotify sets back to full as it starts. A stand-in stream of silence, such as
  `pw-cat` on a file of zeros, needs no yes and comes first.

# A game set up for the user

- Before a reply calls a game set up, the session goes through every recommended setting and known
  issue for that game, and checks subtitles, vibration, controller button prompts and online play.
  The reply names what it did not test. For a player in another home it offers the user's
  Tailscale beside a router port.
- A join address omits the game's default port once a join without it worked.
- A test that a game's maps, levels or modes start goes the way the user goes: from the menus, in
  and out again, several times in one run. A start option that opens a map at once skips the change
  from menu to map, where the game restarts its graphics, so it proves only that the map loads. A
  fault that hits some starts and not others is counted over enough tries on both sides, with and
  without the fix, before a reply calls it fixed.
- A test of what a game shows starts it the way the user does, the Play button of its own launcher
  included, and its pictures hold the mouse pointer, as `spectacle -p` takes them. A launcher that
  closes as its game starts can leave the pointer over the game, which neither a start without the
  launcher nor a picture without the pointer shows.
- A check of controller prompts covers every screen the user passes, the films and loading screens
  on the way into a map and out of it included, and looks there for texts that name a key or the
  mouse. Button symbols a session drew itself are called drawn, never the console's own, and are
  held beside a recording of the console's version of that same game before they are offered.
- In a setup of a game meant to be like the original, the session researches how the original
  release ran, such as its frame rate, filtering and effects, and bases every default on that. An
  enhancement a mod forces is turned off or put behind a switch, and no default of Claude's is
  called the user's choice.
- Anything a session adds to the Steam Machine or Steam's Gaming Mode starts, takes every input and
  closes with a controller alone. It never waits for a key press, and it opens the on-screen
  keyboard only where text such as a password is needed.

# Output a person feels, sees or hears

- Before a session puts a rumble, haptic, light or sound test that the user did not notice down to
  a driver, code or connection, it reads the battery level of each device in the test, such as
  `capacity_level` under `/sys/class/power_supply/` on Linux or a log that records it, and a test
  job of its own logs that level beside each result. A level reported low is the first cause the
  reply names, and the next test runs on fresh or charged batteries.
- A test whose result only the user can observe runs only after the user says they are ready for it:
  "whenever you need i/o evalution from me assume always that im afk so ask before doing tests like
  these that you need my evaluation from" [2026-11-28], said after a session sent rumble tests to a
  DualSense and asked each time afterwards whether it buzzed. Claude's reading: such a test, such as
  a buzz to feel, a sound to hear, a light to see or a game or app to watch or play, is asked about
  in the next-step box with what to watch for, and starts on the yes; a test whose result a log, a
  file or a screen capture shows runs without asking.
  Claude's own correction, 2026-12-06: a session asked the user twice to press mouse buttons in CS2
  for a recorder that then crashed, once on an event field python-xlib leaves unparsed and once on
  an edit never run. Before the ask, and again after every edit, the tool a test with the user's input
  depends on runs end to end with each event path firing at least once, such as by a click the
  session waits for over the window under test.

# A fault with one cause in several places

- A fault the user reports in one place of a game, its mods or its controller is fixed in that turn
  everywhere its cause reaches. Before building the fix, the session lists each other place the
  cause acts, from the code, the log or the guide a setting came from, such as every change of
  trigger effect or every row of a settings table. The reply names the places it fixed and those it
  left, with the reason, and the next-step box asks about one whose fix would undo something the
  user asked for. This is Claude's reading of "also switching weapons gives this weird vibration too
  like the phone did" [2026-11-30], said 36 minutes after a fix for the phone alone whose own code
  comment named the cause, any change of effect, then "start menu creates the haptic" [2026-12-01].
- Before a job for a symptom on one of the user's machines, such as a game that needs B to close,
  grep `~/.claude/machine-setups.md`, `~/.claude/machine-setups/` and
  `~/.claude/about-me/profile.md` for that symptom and build on a cause recorded there.

# Resolutions under Proton

- A game under Proton draws only at a size in Wine's mode list: the screen's size, a fixed set of
  standard sizes and the display's own modes (`get_screen_sizes` in `dlls/win32u/sysparams.c` of
  Valve's wine). Launch arguments such as `-width` and `-height`, a config file and the game's own
  menu fall back to a listed size when asked for another. Any other size, such as a console's
  1152x640, comes only from a gamescope screen of that size, whose display then reports it as its
  largest mode. Before a session offers a route to a size, it checks the route against this list,
  and a route it could not check is offered as untried.

# A log or overlay set up for a game

- A log, recorder or overlay a session sets up for a game, such as a MangoHud log of each play,
  shows its first record or frame in a test before a reply calls it set up. A Vulkan layer is
  tested off screen at once, with the same config file, on `vkcube --wsi wayland` inside
  `dbus-run-session` with a headless `kwin_wayland --virtual --socket=<name>`, whose screen
  Spectacle captures when run with that `WAYLAND_DISPLAY`. A test that needs the game itself is
  asked about first.

# The library versions a game runs on

- A library version that rules a cause in or out, such as glibc's, is the one inside the place the
  program runs, never the host's alone: Steam from Flathub, whose paths start with
  `~/.var/app/com.valvesoftware.Steam`, runs its games on the glibc of its Flatpak runtime, which
  `flatpak run --command=ldd com.valvesoftware.Steam --version` prints. So before a reply asks a
  person for a version or rules a cause out by one, it asks or reads how the program was installed,
  such as from a path in their log, and asks for the version from inside that install.
