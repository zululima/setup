---
trigger: prompt :: iphone|phone|puhelin|kuva|photo|picture|image|screenshot|kuvakaappau|shortcut|pikakomen|double tap|video|back tap|car-volume|automation|automaatio|noise|sound|audio|record|melu|ääni|nauhoi
trigger: tool :: . :: iphone-shots|iCloud~is~workflow|shortcuts (run|list|sign) :: context
---

# Pictures from the user's iPhone

The user, 2026-11-28: "can mac just read my photos from my iphone xr? so that i wouldnt have to remote
paste images from there", then "a, Back Tap", picked over iCloud Photos and a cable.

Claude's reading:

- A double tap on the back of the iPhone XR runs the shortcut send-to-mac, which saves the newest
  item in Photos into iCloud Drive > Shortcuts > iphone-shots: a video as it is, such as
  `IMG_1234.MOV`, and a photo or screenshot as a JPEG. On the M5 Air that is
  `~/Library/Mobile Documents/iCloud~is~workflow~my~workflows/Documents/iphone-shots/`, and the
  LaunchAgent `local.claude.shot-relay` there, built from `~/.claude/shot-relay/`, moves each file
  from it into `~/Misc/iphone-shots/`, which the Syncthing folder misc carries to the CachyOS
  desktop: the user picked "a, Mac välittää" on 2026-12-13 so the desktop gets them too. Sessions
  on both machines read pictures from `~/Misc/iphone-shots/`, never from the iCloud folder, which
  shot-relay empties. When the user says they sent a video, the session looks there and in
  `~/Downloads`, where AirDrop puts one.
- A reply that asks the user to film a video names the resolution and frame rate to film at, the
  lowest that shows what the session needs, such as 1080p at 30 fps for a look around a room: 4K at
  60 fps carries eight times the pixels per second, so its file is larger and slower to send. The
  user, 2026-12-13: "shared but it took a long time to do the shortcut way. next time tell what
  resoution and fps". Claude's reading: the reply names them in plain words and names where the
  phone sets them only as a screenshot of that screen shows it, as the bullet on steps on the phone
  says.
- A recording the session needs only for its sound, such as a noise to judge, is asked for as an
  audio recording, never as a video. The user, 2026-12-14: "also if you only need audio why not
  tell me to record audio", said after a reply had them film a 2-minute fan sweep at 720p, which
  their own prompt had offered as a video. Claude's reading: the step has them record in Voice
  Memos and save the recording from its share button into the iphone-shots folder of iCloud
  Drive's Shortcuts folder, from which shot-relay moves any file, so it reaches
  `~/Misc/iphone-shots/` like a picture. Until a screenshot shows that share sheet, the step says
  this in plain words and names none of its buttons. A video is asked for only when the session
  needs the picture too, even when the user's prompt says video.
- When the user points to a picture on their phone, such as "the last image i took", the session reads
  the newest file in `~/Misc/iphone-shots/` and never asks the user to paste it. shot-relay moves a
  file only once iCloud has downloaded it and its size has held for 10 seconds, and logs each move,
  or why a file stayed in iCloud, to `~/Library/Logs/shot-relay.log` on the Mac. Pictures have
  taken from 4 to 38 minutes to reach the Mac, and reach the desktop only while the Mac is on and
  online, so when the folder is empty or its newest file is older than the picture the user means,
  the session keeps checking in
  the background for up to 45 minutes and answers the rest of the prompt meanwhile. No reply before
  then says the shortcut has not synced or did not run, or asks the user to send the picture again
  another way, such as by AirDrop. A saved file
  keeps the date the item was taken, so a check or a wait for a new one compares the folder's file
  names with those it held before, never file dates. A 704 MB video reached the Mac within a few
  minutes of the double tap.
- The user, 2026-12-02: "could the double tap remove the screenshots from my icloud and photos after
  youve read it". Claude's reading: in the turn a session reads a picture from
  `~/Misc/iphone-shots/`, it moves it to `~/.claude/archive/iphone-photos/shots/`, so the notes that
  cite a picture by name find it there; shot-relay has already taken it out of iCloud Drive.
- A step on the phone names only labels seen in its own screenshots, never ones from Apple's
  guides: on 2026-11-28 a session gave "Ask Before Running" from Apple's Shortcuts guide for iOS
  18.0, and the Wi-Fi automation screen on the phone's iOS 18.7.12 (`IMG_5516.jpeg` in
  `~/.claude/archive/iphone-photos/shots/`) shows Run After Confirmation and Run Immediately instead,
  with no switch for notifications. When no screenshot shows the screen yet, the step asks for one
  before naming its controls: the user takes it with the side button and volume up, then double
  taps the back, since the double tap sends the newest item in Photos and takes no screenshot
  itself. A prompt the phone shows while a shortcut runs, such as
  one asking whether it may delete photos, counts too: until a screenshot shows its buttons, the
  step says in plain words what to allow, as on 2026-12-02, after a reply named "Delete Always"
  from a web guide.
- A step for an iPhone that no screenshot shows, such as a family member's, takes its labels from
  Apple's own pages in the language the step is written in, from the part for the iOS version the
  phone runs, which the phone's entry in `~/.claude/about-me/profile.md` gives. Apple's pages follow
  the newest iOS and give an older version's path only in a sentence of their own, as the iCloud
  Photos page does for iOS 26. A label that no Apple page in that language gives is named as not
  checked, with the English label beside it.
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
  An If that compares with a fixed choice, such as Media Type is Video, keeps the choice in
  `WFEnumeration` as a plain string: written as a `WFStringSubstitutableState` dict, it imports as
  Choose.
  The editor's tokens open only on a real mouse click (a CGEvent), not on AXPress, and `shortcuts
  run` needs `< /dev/null` and may not exit after a run that ends cleanly, so its log in
  BackgroundShortcutRunner shows which actions ran. When the scroll wheel does nothing in the
  editor, Home and End jump to the top and bottom. A copy made with File > Duplicate, with the
  steps the Mac must not run removed, such as Set Focus, runs on the Mac to show which If branch a
  change takes, and is deleted after. Claude's reading: the session adds a new version
  there itself, after asking for the Shortcuts window, and reads from the Mac's library which
  version the phone has, rather than handing the add or that question to the user; until the
  library has a new version, a reply says the phone still runs the old one.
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
- The setup and what is still to do are in the Pictures entry of `~/.claude/about-me/profile.md`.
