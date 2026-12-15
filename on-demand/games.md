---
trigger: tool :: ^Bash$ :: steam://|-applaunch|retroarch|dolphin|lutris|heroic|gamescope|pcsx2|ryujinx|cemu|duckstation|rumble|haptic|power_supply :: context
trigger: prompt :: steam|dualsense|controller|ohjain|rumble|vibrat|haptic|(^|[^[:alpha:]])(game|games|peli|pelit)([^[:alpha:]]|$)
---

# Games and apps started for a test

- A game or app a session starts for a test is closed by the session once the test is done and
  before the reply, also while the user is at the machine and pressed something in it for the
  test, unless the user says in that session that they want to keep playing or using it.

# Output a person feels, sees or hears

- Before a session puts a rumble, haptic, light or sound test that the user did not notice down to
  a driver, code or connection, it reads the battery level of each device in the test, such as
  `capacity_level` under `/sys/class/power_supply/` on Linux or a log that records it, and a test
  job of its own logs that level beside each result. A level reported low is the first cause the
  reply names, and the next test runs on fresh or charged batteries.

# Resolutions under Proton

- A game under Proton draws only at a size in Wine's mode list: the screen's size, a fixed set of
  standard sizes and the display's own modes (`get_screen_sizes` in `dlls/win32u/sysparams.c` of
  Valve's wine). Launch arguments such as `-width` and `-height`, a config file and the game's own
  menu fall back to a listed size when asked for another. Any other size, such as a console's
  1152x640, comes only from a gamescope screen of that size, whose display then reports it as its
  largest mode. Before a session offers a route to a size, it checks the route against this list,
  and a route it could not check is offered as untried.

# A game Steam keeps running after it quits

- Steam on Linux counts a library entry as running until every process under its `reaper` has
  ended, Linux ones too, such as the `catatonit -P` that podman leaves behind when Konsole checks
  for distrobox containers. A wrapper that cleans up after a game waits for the game's own process
  to exit, then logs every other process under the reaper and ends them all, never only the
  Windows ones.
- Before a job for a symptom on one of the user's machines, such as a game that needs B to close,
  grep `~/.claude/machine-setups.md` and `~/.claude/about-me/profile.md` for that symptom and
  build on a cause recorded there.

# A log or overlay set up for a game

- A log, recorder or overlay a session sets up for a game, such as a MangoHud log of each play,
  shows its first record or frame in a test before a reply calls it set up. A Vulkan layer is
  tested off screen at once, with the same config file, on `vkcube --wsi wayland` inside
  `dbus-run-session` with a headless `kwin_wayland --virtual --socket=<name>`, whose screen
  Spectacle captures when run with that `WAYLAND_DISPLAY`. A test that needs the game itself is
  asked about first.
