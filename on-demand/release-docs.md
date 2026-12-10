---
trigger: tool :: ^Bash$ :: raw\.githubusercontent\.com|gh api[^"]*/contents|github\.com/[^/"]+/[^/"]+/blob/ :: context
trigger: tool :: ^(WebFetch|Agent)$ :: raw\.githubusercontent\.com|github\.com/[^/"]+/[^/"]+/(blob|tree)/ :: context
---

# A project's docs at the release a reply recommends

- An option, feature or default a reply names from a project's docs, config or code is read at the
  release the reply recommends, such as its latest tag, and the link the reply gives points at that
  tag. The default branch can hold options no release has yet: a reply that names one says it is
  unreleased and which commit added it.
