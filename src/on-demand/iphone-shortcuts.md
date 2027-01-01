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
  A Find step, such as Find Photos, built right after a step that gives an output, such as Match
  Text, imports as Filter of that output and never searches the library, also with an If between the
  two. One that stands first in its loop imports as Find, so a session builds the search there and
  reads in the editor after the import that every search says Find.
  When computer use holds the Shortcuts app for clicks only, a session types, presses and picks
  nothing there, so it changes no step's text and deletes no shortcut there: a new shortcut goes in
  as a signed file under a new name, and a deletion goes through the phone's screen, as
  `~/.claude/on-demand/iphone-cable.md` says. Opening that file is the user's step, since the Bash
  tool's sandbox refuses `open` and clicks alone import no file: the reply gives the `open` command
  with the file's full path in a `bash` block, and every question about it, before the build too, asks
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
- `shortcuts sign` marks the file it writes as purgeable, so macOS may delete it when it frees disk
  space. A session therefore signs into its temporary folder and puts a plain copy, made with
  `cat <signed> > <file>` or `cp`, where the user opens it: the copy holds the same bytes without
  the mark. Foundation's `isPurgeableKey` reads the mark. Before each reply that gives an `open`
  command for such a file, the session checks that the file is still there.
- A shortcut that takes items of more than one kind, such as photos and videos from the Share menu,
  counts as done only once one item of each kind has gone through its current version on the phone,
  the kinds a change was not about included. Until then every reply on it, and its notes, name each
  kind that has not run. A property only one kind has, such as a video's Duration, is read only in a
  branch that has settled the kind: Shortcuts stops the whole run on an item it cannot convert, as
  in "couldn't convert from Photo Media to Media", rather than counting the test as false.
- The user, 2026-12-19: "what. we cant just package a ytdlp app and use that?", said after a session
  built a shortcut that runs yt-dlp in a-Shell on the answer "Phone only", while the first prompt had
  asked to build an app and the closing question had offered only that shortcut and a route through
  another machine. Claude's reading: when the user asks for an app on the iPhone, every question on
  how to build it keeps that app among its options, with its cost, and a shortcut or a script run in
  another app is offered beside it and built only once the user picks it by name.
- The user, 2027-01-01: "my iphone is in english so finnish commands might not get registered", said
  after sessions had named two shortcuts for Siri in Finnish without reading the phone's language.
  Claude's reading: a shortcut the user is to start by voice gets its name only once the session
  has read the device's language, with `ideviceinfo -q com.apple.international` over the cable. The
  name is in that language, or in Siri's own where a screenshot shows Siri set to another one, and
  it is none of the phrases that the app behind it already gives Siri, which the app's
  `AppShortcuts.loctable` on the Mac lists per language. It is a plain word for what the shortcut
  does, the nearest to one the user typed, such as Dictate, never a catchphrase: the user
  turned down two that same day, then wrote "why not just dictate".
- A shortcut that an automation on the phone runs, such as car-volume, also follows
  `~/.claude/on-demand/iphone-automations.md`.
