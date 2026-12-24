---
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: location\.(hash|search|href|pathname)|URLSearchParams|useSearchParams|usePathname|hashchange|popstate|onOpenURL|applinks|intent-filter|deep ?link|scrollIntoView|localStorage\.getItem|sessionStorage\.getItem :: context
trigger: prompt :: deep ?link|universal link|(hash|anchor|section) link|link to (a|the) (section|heading|tab)|syvälink|ankkurilink
---

# Ways into a page or screen

- A feature that depends on how its page or screen was reached, such as one that reads the address,
  its `#` part, a deep link or a setting read on first load, is tested from each way a user gets
  there: moving there inside the app, a typed or bookmarked address, a link from another page or
  app, and a link to a section of it.
