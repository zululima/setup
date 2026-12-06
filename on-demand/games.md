---
trigger: tool :: ^Bash$ :: steam://|-applaunch|retroarch|dolphin|lutris|heroic|gamescope|pcsx2|ryujinx|cemu|duckstation :: context
trigger: prompt :: steam|dualsense|controller|ohjain|(^|[^[:alpha:]])(game|games|peli|pelit)([^[:alpha:]]|$)
---

# Games and apps started for a test

- A game or app a session starts for a test is closed by the session once the test is done and
  before the reply, also while the user is at the machine and pressed something in it for the
  test, unless the user says in that session that they want to keep playing or using it.
