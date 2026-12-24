---
trigger: prompt :: (^|[^[:alpha:]])(sign(ed|ing|s)?|log(ged|ging|s)?)[ -]?(me |us )?(in|into|out|back in)([^[:alpha:]]|$)|(^|[^[:alpha:]])(logins?|credentials?)([^[:alpha:]]|$)|(session|token|certificate|login) (has |is |was )?expired|kirjaudu|kirjautu
trigger: tool :: ^Bash$ :: (^|[[:space:]"])(auth|sso|account)?[[:space:]]*(login|signin)([[:space:]"\\]|$)|notarytool|altool|store-credentials :: context
trigger: tool :: ^mcp__claude-in-chrome__navigate$ :: log-?in|sign-?in|/auth|//(accounts|idmsa|appleid)\. :: context
---

# Sign-ins that keep ending

- When a sign-in that a tool or an upload depends on fails or expires a second time, the session
  finds out why and proposes a lasting credential, such as an API key, in place of another sign-in.
