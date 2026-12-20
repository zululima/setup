---
trigger: tool :: ^WebSearch$ :: . :: context
trigger: tool :: ^Bash$ :: curl[^|]*(support|help|docs|faq)[./-] :: context
---

# Help articles and the version they describe

- A help article that a reply rests on for how an app or service works, such as how to restore it
  on a new phone, is read with its modified date. Before a reply rests on one more than a year old,
  the session searches the vendor's help centre for newer articles on the same subject, since a
  later version can add a mode the old article leaves out, such as a self-custody wallet beside a
  custodial one. A reply that finds more than one mode says how the user tells which one they use,
  and gives the steps for each. "lol what i thought [the app] is non custodial" [2026-12-20], said
  after a reply on moving a wallet app to a new phone gave only its custodial restore, from an
  article of July 2024, while articles of August 2025 describe a self-custody wallet in the same
  app.
