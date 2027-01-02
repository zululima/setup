---
trigger: tool :: ^(Write|Edit|MultiEdit|Bash)$ :: LaunchOptions|localconfig\.vdf|compatibilitytools\.d|LD_PRELOAD=|DYLD_INSERT_LIBRARIES|WINEDLLOVERRIDES|user\.reg|AppDefaults|/autostart/|\.desktop"|ProgramArguments|ExecStart= :: context
trigger: tool :: ^Bash$ :: uinput|XTestFake|xdotool|ydotool|wtype :: context
trigger: prompt :: launch (option|command|script)|käynnistysvalin|(game|app|program|peli|ohjelma|sovellus)[^.?!]{0,20}((did|does|is|wo|ca)n.?t|not) (start|launch|open)|ei (käynnisty|lähde käyntiin)|(start|launch|käynnist)[^.?!]{0,30}(steam|proton|wrapper|gamescope)
---

# Changes to how a program starts

- A change to how a program starts on one of the user's devices is tested first in the environment
  its real launcher gives it, such as Steam with the libraries it adds. It logs its errors and goes
  back by itself to the last start that worked, so a failed try never leaves the program unable to
  start. A setting the program reads at start, such as one in a Wine registry file, is such a
  change.
- A setting a session writes into a program's own file, such as Steam's `localconfig.vdf`, has its
  name and its place in the file read from a source or the program's own files before the first
  write. It counts as set only once the program is seen to act on it, such as by a helper it no
  longer starts: a program also keeps lines it never reads, so a line that is still there after the
  program's own start shows nothing. Until then a reply calls the setting written and untested,
  never the feature on or off.
- What no test can give the start, such as an online sign-in or an anticheat, the reply names beside
  the change, with the words that the program may fail to start for that reason and how the change
  is taken back. No reply says that the program works now until a start in the user's own setup has
  worked.
- The session makes that start itself, through the real launcher with the user's saved sign-in,
  whenever the machine lets it, asks first only for the windows it opens, and closes what it started.
  A start is the user's step only for a part the session cannot take, such as a password. A crash the
  user met and a test in a copy does not show is repeated in the user's own setup before any cause is
  named, and each thing the copy leaves out or replaces, such as the sound device, its sample rate,
  the network or the launcher, is changed one at a time until the crash goes.
- `launchctl bootstrap` runs an agent with `RunAtLoad` at once, so one that opens an app opens it
  there and then, and `open -g` does not keep it behind: an app that already runs can bring itself
  to the front when it is opened again. The session asks before that run, as for any window, or
  leaves the plist in `~/Library/LaunchAgents` for the next login to load and calls it not run.
- A test on the user's own screen that goes through a game's menus with key presses looks at a
  picture before each press that chooses something, and presses only once the picture shows the
  pointer on that row, never after a set number of presses or seconds, since an opening film or a
  loading screen ends at another moment on each start. The same script first reaches its end off
  screen, on the same game files, before the user is asked for their screen.
- A game's start through Steam also opens Steam's overlay, takes a Steam screenshot, closes the
  overlay and then shows that the game still draws new frames, before a reply calls the game ready
  to play. An off-screen start outside Steam loads no overlay, so it cannot show a freeze the
  overlay causes, and a reply after such a start alone names the overlay as not tested.
- A start, also one in a copy, counts as one that worked only once a picture shows the program's own
  window past its console or loading screen, such as a game's menu, or its own log shows that it got
  there. That its process runs, for however long, is no pass: a start that hangs keeps its process
  too. No note calls a way to start a program tested on less.
- A change a start makes for a game, such as the screen's refresh rate, comes on when the game itself
  starts and goes when it ends, never while only its launcher is open.
- Steam on Linux counts a library entry as running until every process under its `reaper` has
  ended, Linux ones too, such as the `catatonit -P` that podman leaves behind when Konsole checks
  for distrobox containers. A wrapper that cleans up after a game waits for the game's own process
  to exit, then logs every other process under the reaper and ends them all, never only the
  Windows ones.
