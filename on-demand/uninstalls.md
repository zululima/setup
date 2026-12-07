---
trigger: tool :: ^Bash$ :: brew (uninstall|remove|rm)[[:space:]]|rm [^|;&]*Applications/ :: context
trigger: prompt :: uninstall
---

# Uninstalling an app

- An app a session uninstalls on a Mac, such as one installed for a test, also comes out of the
  Dock in the same turn: `brew uninstall`, `--zap` included, and a deleted bundle leave its tile in
  the Dock's `persistent-apps`, where the user still sees it. The session exports the Dock's
  settings with `defaults export com.apple.dock` to a file, deletes the tile there with PlistBuddy,
  loads the file back with `defaults import com.apple.dock`, runs `killall Dock`, and checks with
  `defaults read com.apple.dock persistent-apps` that the tile is gone.
