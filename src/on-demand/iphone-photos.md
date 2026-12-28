---
trigger: prompt :: iphone|shortcut|pikakomen|automation|automaatio|car-volume|back tap|double[ -]?tap|screenshot|kuvakaappau|send-to-mac|send[ -]photos?[ -]to[ -]mac
trigger: prompt :: (^|[^[:alpha:]])(my|on|from) phone([^[:alpha:] ]|$| [^n])|(^|[^[:alpha:]])puheli(n|me[[:alpha:]]*)([^[:alpha:]]|$)
trigger: prompt :: (^|[^[:alpha:]])(sent|send|sending|took|take|taking|shared|film|filmed|otin|otan|otettu|ottanut|ottaa|lähet[[:alpha:]]*)[^[:alpha:].?!]([^.?!]{0,30}[^[:alpha:]])?(photo|picture|image|video|clip|kuva)
trigger: prompt :: (photo|picture|image|video|clip)s? (that )?i[^[:alpha:]]|(kuva|video)[[:alpha:]]* (on )?(otettu|lähetetty)
trigger: prompt :: (^|[^[:alpha:]])(fan|the|make|makes) noise([^[:alpha:]]|$)|(^|[^[:alpha:]])melu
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
- When the user points to a picture on their phone, such as "the last image i took" or "the latest
  screenshot", the session reads
  the newest file in `~/Misc/iphone-shots/` and never asks the user to paste it. A prompt that asks
  about a screenshot and attaches none means one the double tap is sending, also when it names an
  app the screenshot shows: "whats the latest screenshot about on my messages" [2026-12-23], then
  "no i double tapped", said after a session looked for the picture in the Messages app and in
  Slack. Claude's reading: when the folder's newest file is older than the prompt by more than a few
  minutes, the session lists the folder again after a minute, before it opens any app, and once more
  right before its reply, since that picture landed 4 seconds after the first look. shot-relay moves a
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
- Steps for an iPhone are written in the language the phone runs, whatever language the prompt is
  in: the user asked for steps again in Finnish, as the phone was [2026-12-28]. The phone's entry in
  `~/.claude/about-me/profile.md` gives that language and its iOS version, or, over the cable,
  `ideviceinfo -q com.apple.international`. A step that no screenshot shows, such as one on a family
  member's phone, takes its iOS labels from Apple's own pages in that language, from the part for
  the iOS version the phone runs, and an app's labels from the app's own translation, such as the
  strings file of an open-source app at its latest release tag. Apple's pages follow the newest iOS
  and give an older version's path only in a sentence of their own, as the iCloud Photos page does
  for iOS 26. A label that no such source gives is named as not checked, with the English label
  beside it.
- The setup and what is still to do are in the Pictures entry of `~/.claude/about-me/profile.md`.
