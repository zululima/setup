---
trigger: prompt :: (^|[^[:alpha:]])cvss([^[:alpha:]]|$)
trigger: tool :: ^(Write|Edit)$ :: CVSS:[34] :: context
trigger: reply-words :: cvss :: 1
---

# CVSS scores

The user, 2026-12-22: "but why would a case thats just a mistake increase the cvss", said after a
reply gave a hole a higher score for a server that still ran with a public default secret.

- A CVSS 3.1 base score rates the hole in the code. A setup mistake that the project's own docs warn
  against, such as a default secret left in place, never raises it: section 2.3.3 of the user guide
  at `https://www.first.org/cvss/v3-1/user-guide` leaves such setups out. A setup the docs allow and
  the attack needs is scored as if it were in place.
- The mistake is a weakness of its own with a score of its own. Where one server is known to have
  it, that server gets an environmental score, or the two weaknesses a chained score listed beside
  their own scores, each called by that name.
- Claude's reading: a reply that gives a score asks the user nothing about a server's setup unless
  the answer changes the base score, and says where the answer can be read when it does ask.
