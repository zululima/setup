---
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: \.claude/projects/[^/]+/memory/ :: block
trigger: tool :: ^Bash$ :: (>|tee |sed -i|perl -i|cp |mv )[^|;&]*\.claude/projects/[^/]+/memory/ :: block
trigger: tool :: . :: \.claude/projects/[^/]+/memory/ :: context
---

# Memory notes

- A memory note states what holds now. When a fact changes, rewrite the sentence that states
  it, never append a paragraph calling an earlier one stale, and re-read the note from disk
  first, since a peer session may have written the same fact.
- An index line is `- [Title](file.md): hook`, with a colon where the built-in memory template shows
  an em dash.
- A memory note that records a correction quotes the user's words and dates them. What Claude reads
  into them is marked as its own inference or left out: a note never adds "always", "never" or
  "convention" where the user said none of them, and never narrows a rule in `~/.claude/CLAUDE.md`.
  A claim that rests on a note keeps the note's date and qualifiers, "as of 2026-10-02 one of the
  four fits" and not "all four fit", and the note is re-read before a plan depends on it.
