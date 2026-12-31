# My iPhone

The shortcuts and automations Claude built for my iPhone, as the Mac's Shortcuts library held them
on 13 December 2026, and work-mode-on and work-mode-off as Claude wrote them on 30 December 2026.
The rules Claude follows for them are in
[`on-demand/iphone-photos.md`](../on-demand/iphone-photos.md).

Claude writes a new shortcut as a file on the Mac, signs it with `shortcuts sign --mode anyone` into
iCloud Drive > Shortcuts and, once I say yes to the Shortcuts window, adds it to the Mac's library.
The Mac's Shortcuts app shares the phone's library through iCloud, so Claude also makes later
changes in the Mac's editor, and the phone runs the new version once iCloud brings it over.

## Shortcuts

| Shortcut | Runs when | What it does |
| --- | --- | --- |
| [send-to-mac](../iphone-shortcuts/send-to-mac.plist) | I double-tap the back of the phone (Back Tap) | saves the newest item in Photos in iCloud Drive > Shortcuts > iphone-shots, a video as it is, a photo or screenshot as a JPEG, then deletes it from Photos if it was a screenshot; [shot-relay](what-you-get.md) on the Mac moves it into `~/Misc/iphone-shots`, where Claude Code on the Mac and on my Linux desktop reads it |
| [send-photos-to-mac](../iphone-shortcuts/send-photos-to-mac.plist) | I pick photos or videos in Photos and share them to it from the Share menu, or run it on its own and pick them then | saves each video's original from Photos and each photo as a JPEG in the same iphone-shots folder, with the date it was taken, and deletes nothing |
| [airpods-in](../iphone-shortcuts/airpods-in.plist) | the AirPods connect | writes 1 to `state/airpods.txt` in iCloud Drive > Shortcuts, moves the sound to the AirPods and turns the volume down to 50% if it is over 60%, then moves it and turns it down again 2 seconds later |
| [airpods-out](../iphone-shortcuts/airpods-out.plist) | the AirPods disconnect | writes 0 there |
| [car-volume](../iphone-shortcuts/car-volume.plist) | the phone connects to the car's Bluetooth FM transmitter | turns Do Not Disturb on, then reads `state/airpods.txt`: with the AirPods in, it moves the sound to them and turns it down to 50% if it is over 60%; otherwise it moves the sound to the car and sets the volume to 100%, unless the file says by then that the AirPods are in |
| [car-off](../iphone-shortcuts/car-off.plist) | the phone disconnects from the car | turns Do Not Disturb off and, unless the AirPods are in, sets the volume to 25% and pauses |
| [work-mode-on](../iphone-shortcuts/work-mode-on.plist) | the Work Focus turns on | writes `on` to `state/work-mode.txt` in iCloud Drive > Shortcuts, which [shot-relay](what-you-get.md) copies to where the `away-push` mod reads it, so new questions reach the phone while I am away from my computers |
| [work-mode-off](../iphone-shortcuts/work-mode-off.plist) | the Work Focus turns off | writes `off` there |

The airpods and car shortcuts run from personal automations on the phone. The files car-volume and
car-off write in `state/` show both running on drives since 5 December 2026. The turn-down to 50%
was added on 7 December 2026 and is not yet seen working with the AirPods.

The Work Focus starts the two work-mode shortcuts. On 31 December 2026, with the phone unlocked,
their word reached the Mac 6 seconds after Work turned on and 15 seconds after it turned off.

Each link opens the shortcut as an unsigned property list. send-photos-to-mac is the file Claude
wrote, icon included. The others are copied from the Mac's library and have no icon, so they import
with the default one, and their Change Playback Destination steps name the device but leave out its
Bluetooth address, so pick your own AirPods and car device in each after import. `shortcuts sign`
reads only the binary form, so convert the file first. The work-mode files are as Claude wrote them
too, icon included, and hold no trigger: on the phone, add When Work Is Turned On or Off as the
first block of each. For car-off:

```zsh
plutil -convert binary1 -o "${TMPDIR}car-off.shortcut" \
  ~/.claude/iphone-shortcuts/car-off.plist && \
  shortcuts sign --mode anyone --input "${TMPDIR}car-off.shortcut" \
  --output ~/Library/Mobile\ Documents/iCloud~is~workflow~my~workflows/Documents/car-off.shortcut
```

## Why it works this way

- send-to-mac sends only the newest photo or video, so an older photo or video, or several at once,
  goes through send-photos-to-mac in the Share menu. It finds that item with Find Photos sorted by
  date, since Get Latest Photos skips videos.
- send-photos-to-mac receives Media as well as Images and Photo media, since the Share menu offers
  it for a video only then. It first looks each shared item up in Photos by its name and saves the
  original of one that Photos calls a video, since iOS hands a video over converted: a 4K 60 fps
  HEVC video arrived as 4K H.264 at about 30 fps under the original's name. An item Photos does not
  find or does not call a video counts as one by its file extension, mov, mp4 or m4v, and any other
  is saved as a JPEG. It never reads an item's duration: that stopped the whole run on every photo,
  as Shortcuts could not convert one to Media.
- The search stands first in its loop, since a Find Photos step that follows one with an output is
  imported as a filter of that output and never searches the library.
- On 31 December 2026 a photo and an 8-second 4K 60 fps video went through it on the phone, the
  video as the original with the same byte count. Its first run asks to save the item to a file, and
  Always Allow, given on a photo, stopped that question for a video too.
- Shortcuts has no action that tells which audio output or Bluetooth device is connected, only one
  that sets the output, so the AirPods automations keep that state in a file the car shortcuts read.
- The Mac can read neither the phone's Focus state nor its automation runs, so car-volume and
  car-off each write how far a run got to a file of their own in `state/`, and work-mode-on and
  work-mode-off write whether the Work Focus is on.
- A step that keeps me safe, such as Do Not Disturb while driving, is the first action of the
  shortcut, before anything that can fail.
- iOS shows a banner each time an automation runs. Settings > Screen Time > See All App & Website
  Activity > Notifications > Shortcuts turned off hides them, and may turn itself back on after a
  restart.
- Settings > Apps > Shortcuts > Advanced > Allow Deleting Without Confirmation is on, so send-to-mac
  deletes a screenshot without asking.
