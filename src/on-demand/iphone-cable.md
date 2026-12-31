---
trigger: prompt :: iphone|ios app|shortcut|pikakomen|automation|automaatio
trigger: tool :: ^Bash$ :: devicectl|iphone-automation :: context
trigger: reply :: (^|[^[:alpha:]])on (the|your) iphone[^.]{0,20},? (open|go to|tap|turn|switch|choose|select|scroll)([^[:alpha:]]|$)|iphone:?[*]{0,2}:? settings >
---

# Work on the user's iPhone over the cable

- The user, 2026-12-23: "lol what you do that", said after a reply handed them the deletion of two
  shortcuts and a look at the phone's Automation list, 2026-12-25: "can you do that [...] for me
  instead in cable? next time suggest that", said after a reply handed them a Shortcuts setting to
  turn on and a Wi-Fi test to watch, and 2026-12-29: "you turn it on", then "dont ask me to automate
  things like that in future", said after a reply handed them the steps to a Messages setting.
  Claude's reading: a step on the user's iPhone that a session can take over the cable and that the
  request calls for, such as reading or changing a setting or a test and its result, is neither
  handed over as steps nor asked about first. The session takes it in the turn that needs it, with
  the driver that `~/.claude/drafts/iphone-automation/handoff.md` describes, or its copy under
  `~/.claude/archive`, and the reply says what it changed. Only a deletion, a change the request
  does not call for, and an answer to a permission question of iOS, is asked about.
- The user, 2026-12-31: "you do it", said after two replies in a row handed them the switch and the
  Allow button of a Health question that an app of their own had brought up in a session's test.
  Claude's reading: a permission question that comes up on the iPhone in such a test is never handed
  over as steps. The closing question names the app and what it would be allowed, and asks whether
  the session should allow it, and on the yes the session taps it over the cable. The yes covers
  that one question and no later one.
- Before it says a step waits on the user, the session runs `xcrun devicectl list devices`, outside
  the Bash sandbox. A phone listed as connected is used at once, or as soon as another session's
  `run.sh serve` is done with it. Otherwise the reply asks only for what the phone itself needs: to
  plug it into the M5 Air, unlock it, enter the passcode it asks for as the driver starts, and leave
  it alone for a stated time.
- The user, 2026-12-28: "you should also tell that youre going to ask the passcode on iphoen for
  remote control", said after a reply wrote only that the phone may ask for a passcode. Claude's
  reading: the reply that asks for the phone says as a step of its own that the iPhone will ask for
  its passcode within the first minute, that the session's remote control causes it, and what the
  prompt says: "Enter iPhone Passcode for XCTest, Enable UI Automation".
- The user, 2026-12-30: "when im cabled to mac can you make the automated running keep my iphone
  awake and not locked i have to tap it every now and then cuz i have 30s lock", said after they had
  tapped the phone through several runs to keep it from locking. Claude's reading: every run on the
  phone keeps it awake by itself from the passcode to its end, no reply asks the user to tap the
  phone or change its Auto-Lock, and the phone locks as usual once the run is over. The driver does
  this since that day: after 10 seconds with no touch it presses Shift, which changed nothing in
  Today View and its edit mode, the two places it was tried in.
- No session taps the top 130 points of the phone's screen while a notification may drop down there.
  It goes back with a swipe from the left edge, and before a tap up there, such as on the back arrow
  or a switch in a page's first row, it reads the tree of `com.apple.springboard` with `activate=0`
  and waits until no banner shows, as `clear()` in the driver's `announce-off.py` does. When another
  app has come to the front all the same, the session reads nothing in it, goes back, and the reply
  names the app. Claude's own correction, 2026-12-30: a tap meant for the back arrow in Settings
  opened a messaging app from its notification, which can mark a message as read.
- `xcrun devicectl device info
  details` shows whether the phone is on the cable or reached over Wi-Fi, which a test that turns
  Wi-Fi off would cut. Before a session asks for the phone for a test of Wi-Fi or Personal Hotspot,
  it runs `netstat -rn -f inet | grep '^default'` on the Mac: a default route through 172.20.10.1
  is the phone's own hotspot, which the test would cut for every session there, so the test waits
  until the Mac is on another network.
