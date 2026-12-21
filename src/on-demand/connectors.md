---
trigger: tool :: ^(mcp__ccd_connectors__|mcp__mcp-registry__) :: . :: context
trigger: tool :: ^(SendMessage|mcp__ccd_session_mgmt__send_message)$ :: . :: context
---

# Connectors and Claude logins

- Every session the desktop app runs has the connectors of the Claude login the app is signed in
  to now, a session started under another login too, so a connector this session lacks is in no
  other session of the app on this machine. A call to it in another session's transcript, or the
  account id in that session's folder path, shows only what that session had then. So no session
  asks another one on the same machine to use such a connector: the routes are the user signing the
  app in to the login that holds it, connecting it on the current login, or a session on another
  machine whose own listing shows the tool.
