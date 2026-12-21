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

Claude's reading:

- On the M5 Air a shut lid changes nothing for Claude or Chrome while no hold is on: sleep is
  disabled, and away mode quits no app. So a step that waits on the user in a Chrome tab, such as a
  sign-in, a payment approval or personal data to type, says nothing about the lid unless `away-apps
  status`, read in the turn of that reply, shows a hold. Only then does the step say to keep the lid
  open until it is done, and it names the hold as the reason: while training or local dreaming holds
  away mode, a shut lid quits Chrome, and a restarted Chrome has none of the session's tabs. Away
  mode leaves Chrome running only while a session is in a turn that has called Claude in Chrome, and
  quits it once that turn ends, so a tab that waits on the user goes with the quit. The Away mode
  entry of `~/.claude/about-me/profile.md` says how it works, and `away-apps status` shows whether a
  hold is on and whether a session uses Chrome.
- When the user comes back to such a step after a lid close, the session opens the page again from
  where the work lives, such as the shop's order, since a tab's own state, such as a payment token,
  is gone.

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
