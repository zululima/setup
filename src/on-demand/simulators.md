---
trigger: tool :: ^mcp__Claude_Code_iOS_Simulator__ :: . :: context
trigger: tool :: ^Bash$ :: xcrun (simctl|devicectl)|emulator -avd|adb (shell|install|emu) :: context
---

# Simulators and emulators

- Once the iOS simulator panel or a simulator has done its job in a turn, the session closes it
  before the reply: the panel with the simulator tool's `detach`, and simulators and emulators with
  their shutdown commands. A panel where a step waits on the user stays open.
- An app, a game or a web page that runs in a simulator or an emulator plays through the computer's
  own output, so the user hears it over their work. Every such run is silent from its first start,
  through a test build or a page that opens no sound output, never by muting the computer, and a
  brief for a subagent that runs one says so. On macOS `pmset -g assertions`, outside the Bash
  sandbox, names an `iOSSimulatorAudioDevice` for each stream a simulator plays, and a silent run
  shows none. The app's sound is checked by measuring the samples it makes, and one the user is to
  hear waits for their yes.
- A simulator run proves nothing for the user's iPhone, a failure there included. Before a reply
  hands the user a step in an app of theirs on the phone, such as a tap that creates a key, the
  session runs the code behind that step on the phone itself: a probe in the build that an
  environment variable switches on, started with
  `xcrun devicectl device process launch --console --environment-variables` and read from the
  console. The step goes to the user only once that run passes, and drops out when the run did its
  work itself, such as making the key. The probe stays out of the commit.
- A reply that explains how the user's iPhone behaves, or gives a fix for it, from a simulator run
  says in its first lines that the phone itself is not tested yet, and names what differs, such as
  the iOS version or the order of the keyboards. It calls the cause and the fix settled only after
  the same step on the phone, run with the change in, out and in again.
