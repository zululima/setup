---
trigger: prompt :: iphone|ios app|shortcut|pikakomen|share sheet|car-volume|automation|automaatio
trigger: tool :: . :: iCloud~is~workflow|shortcuts (run|list|sign) :: context
---

# Shortcuts and apps for the user's iPhone

- A shortcut a session builds for the phone is only a file in iCloud Drive > Shortcuts until it is
  added to the Shortcuts library, and the phone runs only the copy in its library. The user,
  2026-12-01: "what. i thought you created the car-volume?", said after a reply asked which
  car-volume the phone had run, while the newer one still lay only in iCloud Drive. The M5 Air's
  Shortcuts app shares that library through iCloud. Its import offers Replace for a shortcut of
  the same name, but on 2026-12-01 Replace kept the old copy under its old id, renamed with " 1"
  after an iCloud push, so an automation that runs the shortcut may still run the old copy. The
  fix that worked: Edit > Select All and Copy in the new one's editor, Select All, the Delete key
  and Paste in the old one's, delete the new one from its right-click menu, then File > Rename.
  Edit > Paste puts actions before the selected one, so steps for the end of an If's first branch
  are pasted with Otherwise alone selected, and a click on empty space clears the selection.
  `shortcuts list --show-identifiers` and Shortcuts Events' `action count` read the library with
  no window. A Get File step needs its folder set: without one the editor shows "Get file from
  Shortcut Input" and the step finds nothing; Clear in that token's popover sets it to Shortcuts.
  A signed file keeps the folder when the step carries `WFFile` as a dict of `displayName`
  "Shortcuts", `filename` "Documents" and a `fileLocation` dict of `WFFileLocationType`
  "Shortcuts" and an empty `relativeSubpath`. A file built without `WFWorkflowIcon` comes in with
  a blank tile, and the editor's Edit Icon button, its colours and its symbols answer to the
  background tools' clicks.
  An If that compares with a fixed choice, such as Media Type is Video, keeps the choice in
  `WFEnumeration` as a plain string: written as a `WFStringSubstitutableState` dict, it imports as
  Choose.
  When computer use holds the Shortcuts app for clicks only, a session types, presses and picks
  nothing there, so it changes no step's text and deletes no shortcut there: a new shortcut goes in
  as a signed file under a new name, and a deletion goes through the phone's screen, as the last
  bullet says. Opening that file is the user's step, since the Bash tool's sandbox
  refuses `open` and clicks alone import no file: the reply gives the `open` command with the
  file's full path in a `bash` block, and every question about it, before the build too, asks
  whether the user will run or has run that command, never whether the session shall open the
  Shortcuts window. Once the sheet is up, the session adds the shortcut with its Add Shortcut
  button. From the background tools a click on a tile of the library's grid
  runs the shortcut; its editor opens by a double click on its name in list view. A token's popover
  opens only under full-screen control, which hides every app not granted and leaves it hidden
  after release, so the question before it names those apps, and the reply after it says they are
  hidden. A run of a shortcut with a Pause step pauses what plays on the Mac, which the reply
  names.
  The editor's tokens open only on a real mouse click (a CGEvent), not on AXPress, and `shortcuts
  run` needs `< /dev/null` and may not exit after a run that ends cleanly, so its log in
  BackgroundShortcutRunner shows which actions ran. When the scroll wheel does nothing in the
  editor, Home and End jump to the top and bottom, and the up and down arrows move the selection
  one action and scroll it into view. A delete or a menu pick can shift the view, so a new
  screenshot comes before the next click. A copy made with File > Duplicate, with the
  steps the Mac must not run removed, such as Set Focus, runs on the Mac to show which If branch a
  change takes, and is deleted after. Its If is set so that only a real read of the file passes,
  such as "is wave": the log shows "No bookmark found for file" on Get File steps that read fine,
  and an empty read passes an "is not" test. Claude's reading: the session adds a new version
  there itself, once the user has run the `open` command for its file, and reads from the Mac's
  library which version the phone has, rather than handing the Add Shortcut click or that question
  to the user; until the library has a new version, a reply says the phone still runs the old one.
- On iOS 27 an automation is a trigger block at the top of a shortcut, and the arrow at the end of
  the trigger's line opens its switches, such as Enabled and Confirm Before Run. XCUITest gives that
  arrow, labelled Expand, a frame that lies over the Remove Action button, so a tap by its label
  takes the trigger out. A session that drives the phone's screen taps the arrow at the point a
  screenshot taken right before shows, and reads the trigger, the actions and Enabled on the phone
  again before it leaves the editor. A trigger that Undo brought back had Enabled off. Enabled is
  kept per device: the Mac's list shows as off an automation that is on on the phone, and the Mac's
  switch stays as it is.
- The user, 2026-12-03: "riding a car didnt put a dnd mode on. very dangerous of you", after sessions
  had put car-volume into the Wave-BT-FM connected automation without ever seeing that automation's
  steps, then "lollll why didnt you add the dnd 😃 also shouldn that be in teh shortcut instead of
  the automation?", after a reply handed the user phone steps to add it to the automation. The user,
  2026-12-04: "what. you have already seen the automation :D", after a reply asked for a
  screenshot of that automation, whose steps the user had given in words on 2026-12-01 and
  2026-12-03. Claude's reading: before a session has the user put a shortcut it built into a phone
  automation, or changes a shortcut such an automation runs, it knows the automation's whole
  content, from a screenshot or from the user's own words, which the Car entry of
  `~/.claude/about-me/profile.md` records. Before a step asks the user for a screenshot or a fact
  about the phone, the session reads that entry and searches the user's earlier prompts for it with
  `recall.py --role user`, and asks only for what neither holds. A step that keeps
  the user safe, such as turning on Do Not Disturb while driving ("i just want dnd no different
  autolla ajo dnd so probably in the shortcut not in automation", 2026-12-04), runs before anything that can
  fail: as the first action of the shortcut the automation runs, which the session adds itself in
  the Mac's editor, and only where that editor cannot offer it, as the automation's first step. The
  reply that hands over such a change names that step and where it sits.
- The user, 2026-12-19: "what. we cant just package a ytdlp app and use that?", said after a session
  built a shortcut that runs yt-dlp in a-Shell on the answer "Phone only", while the first prompt had
  asked to build an app and the closing question had offered only that shortcut and a route through
  another machine. Claude's reading: when the user asks for an app on the iPhone, every question on
  how to build it keeps that app among its options, with its cost, and a shortcut or a script run in
  another app is offered beside it and built only once the user picks it by name.
- The user, 2026-12-02: "i started car, then plugged in airpods and sound was still 100% and output
  wave", 2026-12-03: "airpods connected then wave it sets output to wave. fix" and 2026-12-07: "wave
  then airpods gave 100% very bad", each said after a round that had fixed only the order last
  reported, with muted copies run on the Mac for that order alone. Claude's reading: before a reply
  hands over a change to a shortcut that a phone automation runs on a device event, the session
  works through every order the events can come in: AirPods in before the car connects, during
  car-volume's waits and later in the drive, AirPods out mid-drive, the car dropping and connecting
  again, leaving the car with AirPods in and without, and the Mac holding the AirPods. For each, it
  adds up the waits of the shortcuts that run at once and writes down where the sound ends and at
  what volume. It runs a muted copy on the Mac, with `state/airpods.txt` set, for each order it can,
  and the reply gives the list, naming each order no copy ran as not run.
- The user, 2026-12-23: "lol what you do that", said after a reply handed them the deletion of two
  shortcuts and a look at the phone's Automation list, and 2026-12-25: "can you do that [...] for me
  instead in cable? next time suggest that", said after a reply handed them a Shortcuts setting to
  turn on and a Wi-Fi test to watch. Claude's reading: a step on the user's iPhone that a session
  can take over the cable, such as reading or changing a setting, a deletion or a test and its
  result, is never handed over as steps. The first reply that needs it offers to do it over the
  cable, in the next-step box, and on the user's yes the session does it with the driver that
  `~/.claude/drafts/iphone-automation/handoff.md` describes, or its copy under `~/.claude/archive`.
  It asks the user only to plug the phone into the M5 Air, unlock it, enter the passcode the phone
  asks for as the driver starts, and leave it alone for a stated time. `xcrun devicectl device info
  details` shows whether the phone is on the cable or reached over Wi-Fi, which a test that turns
  Wi-Fi off would cut.
