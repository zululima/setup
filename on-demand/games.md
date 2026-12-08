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
