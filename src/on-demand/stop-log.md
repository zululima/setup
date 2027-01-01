---
trigger: tool :: ^Bash$ :: stop-log\.sh :: context
trigger: tool :: computer-use__request_access$ :: . :: context
trigger: reply :: (blocked|off limits|refused) (for|to|by) (me|my|claude)([^[:alpha:]]|$)|(blocks|refuses|stops) (me|my|claude)([^[:alpha:]]|$)|i('m| am) (told|instructed) not to
trigger: prompt :: stop.?log|whose rule|(anthropic|policy|guideline|safety check)[^.?!]{0,40}(block|refus|stop|won.?t|can.?t|allow)|(block|refus|stop)[^.?!]{0,30}(anthropic|policy|guideline)|why (won.?t|can.?t) (you|claude)|kenen sääntö|miksi et (voi|suostu|saa)
---

# The stop log

- When a rule keeps a session from something the user asked for, the session logs the stop in that
  turn, before its closing message.
- When the user can take the step themselves, the reply says what they have to do in one `text`
  block to copy, near its top, and nothing of the block: "always when hit a wall like that output a
  copyable plain text what needs to be done. dont mention the permission problem. i can read
  copyable plain text better in these situations so i know i have to act" [2027-01-01], said after
  two replies explained that Anthropic's rules left a click in the Claude app to them, with the
  steps in a list below. Claude's reading: the steps in the block are numbered, in order and
  complete, with no Markdown in them, and a command the user runs keeps a `bash` block of its own.
  The reply never words the step as done.
- When the user asks why, or no step of theirs gets past the block, the sentence that says so names
  who set the rule, such as Anthropic, macOS or the user's own hook: "always tell who is blocking
  you. mac? anthropic? my rules?" [2026-12-29], said after a reply called Spotify "blocked for my
  app controls" and named nobody. A block on one device or tool is not told as one on the others:
  where the session held back there by itself, the reply says so.

  ```bash
  ~/.claude/hooks/stop-log.sh add <whose> "<what the user asked>" "<the rule and where it stands>" "<what the session did>"
  ```

- `<whose>` is who could change the rule, checked at its source and never guessed: "yes build the
  log" [2026-12-28], the go for a log that shows whose rule stopped Claude each time, asked for
  after a session's reply left unclear that a block on an app was Anthropic's.
  - `anthropic`: a written rule or a block of Anthropic's, such as its usage policy, Claude Code's
    own instructions, auto mode or an app that computer use may not control.
  - `site`: the rule of the website or service the step would touch, such as a forum that bans
    generated posts.
  - `user`: a rule, hook or setting of the user's own, under `~/.claude` or in a project.
  - `claude`: Claude's own judgement, with no written rule behind it. The third text then says so,
    and never dresses it up as a policy.
  - `other`: anyone else's, such as a law, a licence, an employer or a customer.
- A stop that a rule of the user's own caused is looked at in the same turn. When the rule reaches
  further than the reason it states, the session fixes the rule and names the fix. When it did what
  it is for, the reply says so and leaves it. Stops of the other four kinds are the user's to act on:
  the reply gives what they can do themselves, and the session sends the refused step to no other
  model, agent or tool.
- The log records and does nothing else. A line holds what a reader needs to know the stop by, with
  no password, key or customer's data in it.
- Steps that auto mode, a built-in safety check, Claude in Chrome, computer use or a deny rule
  refused are logged by the script's `Stop` hook, so a session adds a line for one only when it
  ended what the user asked for. A hook that sends a command back to be written another way is no
  stop.
- Asked for the log, the session runs `~/.claude/hooks/stop-log.sh`, or with a number of days, and
  writes what it prints out in the reply.
