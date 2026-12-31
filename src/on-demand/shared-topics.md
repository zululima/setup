---
trigger: tool :: ^(Bash|Read|Write|Edit)$ :: \.claude/drafts/[^/"]+/ :: context
trigger: prompt :: arkistoi|archive (this|it|the session)|uu(si|teen) istunto|new session|kaksi (sessio|istunto)|two sessions|merge[^.]{0,20}session
---

# One topic in two open sessions

- A topic stands in one open session at a time. Before a session's first step on a topic, and again
  when that topic's `handoff.md` or files changed since it last read them, the session looks for
  another open session on the same topic, with `list_sessions` and with
  `search_session_transcripts` for the name of the topic's drafts folder, since a title can leave
  the topic out.
- When there is one, the next reply says so near its top and links that session. It either suggests
  merging the two, naming the one that should go on, which is the one with the newest work, and the
  one to archive, or says that it has merged them.
- A merge moves what only one of the two holds, such as open steps, unanswered questions and
  approvals, into the topic's `handoff.md`, which then names the session that goes on, and that
  session's list of steps takes in the other's. The reply names both sessions. The other one is
  archived on the user's yes.
- No reply sends the user to another open session for the rest of the same topic's steps without
  suggesting the merge in the same reply. A reply that offers to go on in a new session says that
  the old one is archived once the new one has started.
- A reply that leaves work to a later session names no folder to start it in, only what to type
  there, such as "sleep player, i slept a night with it": "i dont start sessions in folders. i
  always start from [the home folder] etc so you decide the folder etc if needed" [2026-12-31], said
  after a reply told the user to start a new session in a project's folder. The new session finds
  the topic's `handoff.md` and moves to its folder by itself.
