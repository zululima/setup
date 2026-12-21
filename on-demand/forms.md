---
trigger: tool :: ^mcp__claude-in-chrome__form_input$ :: . :: block
trigger: tool :: ^mcp__claude-in-chrome__computer$ :: "action":"type" :: block
trigger: tool :: ^Skill$ :: "skill":"shopping" :: context
trigger: prompt :: (^|[^[:alpha:]])(order|orders|tilaa|tilaus|tilauksen|checkout|kassa|osta|buy|sign up|signup|rekisteröidy)([^[:alpha:]]|$)
---

# Forms and orders

The user's own details for forms, such as the work email, the employer's details, the name on
their ID and the salutation to use, are in `~/.claude/about-me/forms.md`, a private file. Read it
before filling a form, never ask the user for a detail it holds.

- A checkout or sign-up for a work purchase gets the work email and the employer's name, business
  ID and office address from that file, entered by the session without asking first. The click
  that places the order or pays still waits for the user's yes to the item and the total.
- A field for the name on the user's ID gets the name that file gives, in the form the label asks
  for: a label in the singular, such as Etunimi or First name, gets the first given name alone,
  and only a plural one, such as Etunimet, gets every given name.
- A checkout or sign-up for a personal purchase gets every other field from the background files,
  and its email fields stay empty for the alias the user makes for that shop, a step that names
  the tab and the fields.
- A purchase is personal unless the user says it is for work or that the employer pays, also one
  sent to the office. It goes in the user's own name as a private buyer: at the office, the
  employer's name stands only on the second address line, and no saved recipient or account that
  carries a company, a business ID or a VAT ID, such as a Y-tunnus or an ALV-tunniste, is picked.
- A form that requires a gendered salutation and offers nothing neutral gets the one that file
  names. Where the form allows it, the session picks a neutral option or leaves the field empty,
  and the user's pronouns in every text a session writes stay as their background files state.
- A step that has the user pay, such as a click that buys credits, names what the page shows once
  the payment went through, such as a new row in its list of transactions, for the user to look at
  before the click, unless the session read that page in the same turn: the user may pay while the
  turn runs, after the screenshot it works from.
