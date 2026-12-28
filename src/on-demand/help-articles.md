---
trigger: tool :: ^WebSearch$ :: . :: context
trigger: tool :: ^Bash$ :: curl[^|]*(support|help|docs|faq)[./-] :: context
---

# What a service claims in general and what one item has

- A feature that a service's page claims in general, such as a ranking or a kind of netcode on a
  platform with many games, is no source for the one item a reply is about, such as a single game.
  Before a reply or a report says that the item has it, the session reads the item's own entry,
  such as its row in the list of games or recent matches that the site's public pages load. A
  feature that no such entry shows is given as the service's general claim.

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

# What counts towards a limit

- A figure worked out from a service's limit, such as the most photos a storage plan can hold, waits
  until the session has read the service's own page on what counts towards that limit. Items the page
  exempts, such as photos backed up before a date when they were free, can put far more in the
  account than the limit, so the reply names them beside the figure.
