---
trigger: tool :: ^Bash$ :: AXUIElement|AXShowMenu|kAXFrontmost|System Events|cliclick|ydotool|osascript :: context
trigger: tool :: ^(Write|Edit)$ :: AXUIElement|AXShowMenu|kAXFrontmost :: context
---

# Driving an app through accessibility

- In the Bash tool's sandbox `osascript` reaches no other app: it fails with `Connection Invalid`,
  -1701, -600 or -10822, which says nothing about the script. Where the session's own instructions
  on the sandbox say not to repeat such a call with the sandbox off, no session does, also not to
  read an app only, nor through a script or a flag file that has another program make the same call.
  It reads what it needs from the app's files, a log, the user's screenshot or computer use, whose
  `app_menu` lists the items of a menu and `app_screenshot` shows a window, a browser's too, where it
  may look but not click. It reads a menu that way before a step sends the user to an item in it,
  since an item the session has not seen there may be missing or named otherwise, and gives the user
  the command for the rest.
- A script that drives an app through the accessibility API or System Events, such as one that
  opens a context menu with AXShowMenu or brings an app forward with kAXFrontmost, leaves nothing it
  opened on screen. After each step that can open a menu, sheet or dialog, it lists the app's
  windows with `CGWindowListCopyWindowInfo`, where an open menu is a window above layer 0, and
  closes what it opened with AXCancel before it exits or reports, whatever its own search of the
  app's accessibility tree found: a menu that AXShowMenu opens can be missing from that tree, and a
  click or key press of the user's then picks an item in it.
- Such a script hands the front back to the app that `NSWorkspace.frontmostApplication` named when
  it started, and runs each step that brings an app forward and the steps that follow it in one
  call, since the user may be typing in another window meanwhile.
- A reply names the items a screen shows, such as the rows behind a sidebar's "Show 14 more"
  button, only from a reading of those items: the accessibility tree or a screenshot taken once the
  list is expanded. A count that matches the items expected is no such reading, since rows the app
  leaves out, such as old ones, and rows nobody expected, such as ones the app found on its own,
  can cancel out.
- On macOS 27.3 and later, access to chosen apps alone does not work for Notification Center: System
  Settings saves it and `AXIsProcessTrustedWithOptions` answers yes for it, but each request is
  refused, since `tccd` "does not accept the target com.apple.notificationcenterui, which is signed
  by Apple". So a program that reads or closes banners needs access to the whole Mac, and no step
  sends the user to choose Notification Center. Before a step has the user choose another app signed
  by Apple, the reply says that macOS may refuse it the same way. A yes from that check is no proof
  of access: only a request the app answers is, such as reading its windows.
- On macOS 27.3 and later, a program with access to the whole Mac brings up a blue pill with a count
  in the menu bar each time it uses that access, until the "Live Activity" switch in its own info
  sheet under System Settings > Privacy & Security > System & App Protection Override is off. A
  reply that asks the user to allow such a program names the pill as part of the cost, and the steps
  that allow it end with turning that switch off, which macOS has the user approve.
- Before a session sends the first key press or click to an app that makes calls, such as Signal, it
  checks for a call by the sound the app records, never by the app's own name alone: Signal's calls
  show in `pactl list source-outputs` as `ringrtc`. It looks at the whole page before each press too,
  since a call can sit in a small window on it whose Leave call button takes the Tab key's
  selection. With a call on, it presses nothing until the user says go to a question that names the
  call.
- Before a session changes a setting in an app this way, asks for a go to do it or tells the user
  that it is not set, it reads in the app's own log or files whether the setting is already made. On
  the CachyOS desktop `~/.config/Signal/logs/app.log` has a line `MediaDevice: selecting camera` with
  the end of the camera's id at each change, and the lines on available devices give the start and
  end of the name behind each id.
- A test of whether such a script makes a change on screen starts where the change is not made yet,
  read first from the screen and from any picture the user sent of it, since a script that finds
  nothing to do proves nothing about its clicks. It never undoes an arrangement the user made by
  hand to get there, since the script may not be able to make it again: it runs in another place,
  such as another session's panes, or the box asks first and says what may be lost. Its check
  compares the place and size of each part with what the user asked for, never only that something
  moved.
