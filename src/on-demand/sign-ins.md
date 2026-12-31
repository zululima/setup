---
trigger: prompt :: (^|[^[:alpha:]])(sign(ed|ing|s)?|log(ged|ging|s)?)[ -]?(me |us )?(in|into|out|back in)([^[:alpha:]]|$)|(^|[^[:alpha:]])(logins?|credentials?)([^[:alpha:]]|$)|(session|token|certificate|login) (has |is |was )?expired|kirjaudu|kirjautu
trigger: tool :: ^Bash$ :: (^|[[:space:]"])(auth|sso|account)?[[:space:]]*(login|signin)([[:space:]"\\]|$)|notarytool|altool|store-credentials :: context
trigger: tool :: ^mcp__claude-in-chrome__navigate$ :: log-?in|sign-?in|/auth|//(accounts|idmsa|appleid)\. :: context
trigger: tool :: ^mcp__ccd_turn__wrap_up$ :: "ask":"([^"]*[^[:alpha:]])?(sign(ed|ing)?[ -](in|up)([^[:alpha:]]|$)|accounts?([^[:alpha:]]|$)|kirjaudu|kirjautu|tili) :: block
---

# Sign-ins that keep ending

- When a sign-in that a tool or an upload depends on fails or expires a second time, the session
  finds out why and proposes a lasting credential, such as an API key, in place of another sign-in.

# An account the task works without

- Before a reply gives the user an account to make or a sign-in as a step, the session reads in the
  program's own docs what fails without it. When what the user asked for works without it, it is no
  step and no box question: the session sets up the way that needs no account, and the reply names
  the account in one line as an option, with what it adds: "sign in? tf?" [2026-12-29], said after
  replies listed a reader app's account as a step towards reading a book and a box asked whether it
  was done, while the app's docs say to sign in only to sync with other devices.
- A sign-in the task does need says in its own step what it is for.

# A password a step has the user look up

- Before a step has the user look up a password or key, the session finds out who can open it now. A
  hint in a project's settings, one a tool prints and an old guide only say where it was once kept,
  so the session searches where colleagues talk, such as Slack, for the item's name, and reads how
  the last person who needed it got it. When ordinary users have no access to it, the step is a
  request to someone who has, never a look in the password manager. Which of several commands asks
  for the password is read from the tool's code or a run with stand-ins, and the reply names it.
