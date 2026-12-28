---
trigger: prompt :: iphone|ios app|shortcut|pikakomen|automation|automaatio
trigger: tool :: ^Bash$ :: devicectl|iphone-automation :: context
---

# Work on the user's iPhone over the cable

- The user, 2026-12-23: "lol what you do that", said after a reply handed them the deletion of two
  shortcuts and a look at the phone's Automation list, and 2026-12-25: "can you do that [...] for me
  instead in cable? next time suggest that", said after a reply handed them a Shortcuts setting to
  turn on and a Wi-Fi test to watch. Claude's reading: a step on the user's iPhone that a session
  can take over the cable, such as reading or changing a setting, a deletion or a test and its
  result, is never handed over as steps. The first reply that needs it offers to do it over the
  cable, in the next-step box, and on the user's yes the session does it with the driver that
  `~/.claude/drafts/iphone-automation/handoff.md` describes, or its copy under `~/.claude/archive`.
  It asks the user only to plug the phone into the M5 Air, unlock it, enter the passcode the phone
  asks for as the driver starts, and leave it alone for a stated time.
- The user, 2026-12-28: "you should also tell that youre going to ask the passcode on iphoen for
  remote control", said after a reply wrote only that the phone may ask for a passcode. Claude's
  reading: the reply that asks for the phone says as a step of its own that the iPhone will ask for
  its passcode within the first minute, that the session's remote control causes it, and what the
  prompt says: "Enter iPhone Passcode for XCTest, Enable UI Automation".
- `xcrun devicectl device info
  details` shows whether the phone is on the cable or reached over Wi-Fi, which a test that turns
  Wi-Fi off would cut. Before a session asks for the phone for a test of Wi-Fi or Personal Hotspot,
  it runs `netstat -rn -f inet | grep '^default'` on the Mac: a default route through 172.20.10.1
  is the phone's own hotspot, which the test would cut for every session there, so the test waits
  until the Mac is on another network.
