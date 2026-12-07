---
trigger: tool :: ^Bash$ :: cookie-bridge/front-tab :: context
trigger: prompt :: away-apps|away mode|closed my lid|close my lid|lid shut
---

# Away mode and steps left in Chrome

The user, 2026-12-04: "huh where is it? i closed my lid", after a reply left a PayPal approval in a
Chrome tab for the user and named the tab, but said nothing about the lid. The lid closed while a
training job held away mode: `~/bin/away-apps` quit Chrome at 10:58 and reopened it at 10:59
without the session's tabs, and the payment had to be started again from the shop's order page.

Claude's reading:

- On the M5 Air, a step that waits on the user in a Chrome tab, such as a sign-in, a payment approval
  or personal data to type, says in that step to keep the lid open until it is done. Away mode
  quits Chrome when the lid shuts while training or local dreaming holds it, and a restarted Chrome
  has none of the session's tabs. The Away mode entry of `~/.claude/about-me/profile.md` says how
  it works, and `away-apps status` shows whether a hold is on.
- When the user comes back to such a step after a lid close, the session opens the page again from
  where the work lives, such as the shop's order, since a tab's own state, such as a payment token,
  is gone.
