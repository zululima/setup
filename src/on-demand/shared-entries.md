---
trigger: tool :: ^mcp__.*(draft|message|reply|forward|event|session) :: . :: skip
trigger: tool :: ^mcp__.*(update|create|edit|append|insert|replace|write|batch|move|duplicate) :: contact list|phone (list|number)|staff (list|directory)|yhteystie|puhelinnumero|puhelinluettelo|henkilöstöluettelo|\+358 :: block
trigger: prompt :: (contact|phone|staff|team|people) (list|director|page|table)|yhteystie|puhelinluettelo|henkilöstö|(^|[^[:alpha:]])(wiki|handbook|intranet|notion|confluence)([^[:alpha:]]|$)|shared (doc|page|sheet)
---

# Other people's entries in a shared document

- Another person's own entry in a shared document, such as their row in a contact list with their
  phone number, title and photo, is theirs to add, change or remove. A session never writes one or
  carries it over for them, also when it shows up in another copy such as an old wiki, and never
  proposes to; it may say that the entry is missing from the copy in use.
