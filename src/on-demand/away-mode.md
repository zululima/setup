---
trigger: tool :: ^Bash$ :: cookie-bridge/front-tab :: context
trigger: prompt :: away-apps|away mode|closed my lid|close my lid|lid shut
---

# Away mode and steps left in Chrome

The user, 2026-12-04: "huh where is it? i closed my lid", after a reply left a PayPal approval in a
Chrome tab for the user and named the tab, but said nothing about the lid. The lid closed while a
training job held away mode: `~/bin/away-apps` quit Chrome at 10:58 and reopened it at 10:59
without the session's tabs, and the payment had to be started again from the shop's order page.

The user, 2026-12-21: "also why not close lid things should work exactly then for claude when lid is
closed", after three replies ended a step in a Chrome tab with "keep the lid open until you have
answered here" while `away-apps status` showed no hold, so a shut lid would have quit nothing.

The user, 2026-12-21: "Yes, change it", the answer to whether away mode keeps Chrome open while a
tab of a session waits on them.

Claude's reading:

- On the M5 Air a shut lid changes nothing for Claude or Chrome while no hold is on: sleep is
  disabled, and away mode quits no app. While training or local dreaming holds away mode, a shut lid
  quits Chrome, and a restarted Chrome has none of a session's tabs, so away mode leaves Chrome
  running while a session is in a turn that has called Claude in Chrome, and while a tab that the
  Claude in Chrome calls of a session not archived named is still open at a page. So a step that
  waits on the user in a Chrome tab the session opened, such as a sign-in, a payment approval or
  personal data to type, says nothing about the lid, with a hold on or not.
- A tab that no call of the session named, such as one the user opened, has no such cover. A step
  in one reads `away-apps status` in the turn of that reply and, only when it shows a hold, says to
  keep the lid open until the step is done and names the hold as the reason.
- An open tab of any session not archived keeps Chrome, and its memory, from the local model for as
  long as a hold lasts, so a session closes each tab no step needs, as the `chrome` skill says.
- The Away mode entry of `~/.claude/about-me/profile.md` says how it works, and `away-apps status`
  shows whether a hold is on, whether a session uses Chrome and whether a session's tab is open.
- When the user comes back to a step in a tab that a quit took after all, the session opens the page
  again from where the work lives, such as the shop's order, since a tab's own state, such as a
  payment token, is gone.

The user, 2026-12-18: "your bg tasks say read next lid close but nothing happened", after a reply
said a background check would read the next lid close and open for whether the reopened apps stay
hidden. Local dreaming had ended five minutes before the lid shut, so away mode quit and reopened
nothing, and the check, which waited for a quit in away mode's log, kept waiting without a word.

Claude's reading:

- Away mode acts only while a hold is on. A reply, a step or a background task that waits on a lid
  cycle for it, such as a check of what it reopens, reads `away-apps status` first and says that
  the cycle counts only while training or local dreaming holds it. The wait also ends on a lid that
  shuts with no hold and says so, since such a close leaves every app running and writes nothing to
  away mode's log.
- A test that cannot wait for the next hold asks before it sets a hold of its own with `away-apps
  hold`, since the next lid close then quits the user's apps.
