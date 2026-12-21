---
trigger: prompt :: (^|[^[:alpha:]])(prh|vero|kela|dvv|traficom|maksu|fee)([^[:alpha:]]|$)|perustamis|yhdistysrekister|ohjat|mallisään|asiointi|e-service
trigger: tool :: mcp__claude-in-chrome__(navigate|computer|form_input) :: asiointi\.|suomi\.fi|vero\.fi|kela\.fi :: context
---

# What a service behind a sign-in will produce

- A fee, a route or a text that rests on what an online service behind a sign-in will write or
  accept, such as the rules an authority's guided form generates from its choices and the fee it
  charges for them, is called not checked in every reply that carries that step, until the session
  has seen the output on the service itself. A model text or guide the same body publishes is no
  such check, since the service may word things its own way.
- A step that binds people to that output, such as founders signing a document that has to attach
  the same text, or a payment, comes after that check in the list of steps. The sign-in that lets
  the session read the service's preview comes first, and the session compares the preview with the
  text word by word before the binding step goes to the user.
