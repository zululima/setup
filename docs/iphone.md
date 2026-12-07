# My iPhone

The shortcuts and automations Claude built for my iPhone, as Claude's notes recorded them on 4
December 2026. The rules Claude follows for them are in
[`on-demand/iphone-photos.md`](../on-demand/iphone-photos.md).

Claude writes a new shortcut as a file on the Mac and signs it with `shortcuts sign --mode anyone`,
and I import it on the phone from iCloud Drive > Shortcuts. The Mac's Shortcuts app shares the
phone's library through iCloud, so Claude makes later changes in the Mac's editor, and the phone
runs the new version once iCloud brings it over.

## Shortcuts

| Shortcut | Runs when | What it does |
| --- | --- | --- |
| send-to-mac | I double-tap the back of the phone (Back Tap) | saves the newest photo or screenshot as a JPEG in iCloud Drive > Shortcuts > iphone-shots, where Claude Code on the Mac reads it, then deletes it from Photos if it was a screenshot |
| airpods-in | the AirPods connect | writes 1 to `state/airpods.txt` in iCloud Drive > Shortcuts, then moves the sound to the AirPods |
| airpods-out | the AirPods disconnect | writes 0 there |
| car-volume | the phone connects to the car's Bluetooth FM transmitter | turns Do Not Disturb on, then reads `state/airpods.txt`: with the AirPods in, the sound stays on them; otherwise it moves the sound to the car and sets the volume to 100% |
| car-off | the phone disconnects from the car | turns Do Not Disturb off and, unless the AirPods are in, sets the volume to 25% and pauses |

The last four run from personal automations set to Run Immediately. The Do Not Disturb steps and
car-off were added on 4 December 2026 and are not yet seen working on a drive.

## Why it works this way

- Shortcuts has no action that tells which audio output or Bluetooth device is connected, only one
  that sets the output, so the AirPods automations keep that state in a file the car shortcuts read.
- The Mac can read neither the phone's Focus state nor its automation runs, so car-volume and
  car-off each write how far a run got to a file of their own in `state/`.
- A step that keeps me safe, such as Do Not Disturb while driving, is the first action of the
  shortcut, before anything that can fail.
- iOS shows a banner each time an automation runs. Settings > Screen Time > See All App & Website
  Activity > Notifications > Shortcuts turned off hides them, and may turn itself back on after a
  restart.
- Settings > Apps > Shortcuts > Advanced > Allow Deleting Without Confirmation is on, so send-to-mac
  deletes a screenshot without asking.
