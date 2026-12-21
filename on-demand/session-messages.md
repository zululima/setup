---
trigger: tool :: ^(SendMessage|mcp__ccd_session_mgmt__send_message)$ :: . :: block
---

# Messages to other sessions

- A message to another session, with SendMessage or `send_message`, runs a turn there, and in one
  idle past its prompt cache's lifetime of 5 minutes or an hour that turn first writes its whole
  context to the cache again. So no session messages such a cold session, whose title the `usage`
  mod starts with an ice cube, unless the user asked for that message: an ask another rule calls for
  waits too, and the reply names the session and what the message would say, as for a send that
  failed. Its transcript, read with `list_events`, shows what it found without waking it. A
  session's id in a send or a link is copied from `list_sessions`.
