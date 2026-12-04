---
trigger: tool :: ^mcp__Claude_Code_iOS_Simulator__ :: . :: context
trigger: tool :: ^Bash$ :: xcrun simctl|emulator -avd|adb (shell|install|emu) :: context
---

# Simulators and emulators

- Once the iOS simulator panel or a simulator has done its job in a turn, the session closes it
  before the reply: the panel with the simulator tool's `detach`, and simulators and emulators with
  their shutdown commands. A panel where a step waits on the user stays open.
