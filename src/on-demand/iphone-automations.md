---
trigger: prompt :: automation|automaatio|car-(volume|off|gone)|airpods
trigger: tool :: . :: car-(volume|off|gone)|airpods-(in|out|pause)|iphone-automations :: context
---

# Automations on the user's iPhone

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
