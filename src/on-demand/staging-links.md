---
trigger: prompt :: (^|[^[:alpha:]])stag(e|ing)?(in|iin|issa|ista|illa|ille)?([^[:alpha:]]|$)
trigger: tool :: ^Bash$ :: git push[^;&|"]*stag :: context
---

# A page on staging, shown to someone

- Before a reply calls a page on staging ready to show, or gives a link to it to send, the session
  reads the message or file that asked for the change again and sets it beside what staging shows,
  heading by heading, opened there as the person will open it. Checks of the parts the session built
  do not count as this: they pass while a part nobody put there is missing.
- A part that is missing is put there first, also one that waits on the content system or on a
  decision, such as an ad not yet entered. A commit on the staging branch alone can carry it, so
  that nothing of it reaches the live site: its subject and its code say staging only, it stays off
  the branch of the pull request, and `handoff.md` names it with the step that takes it off again.
- What cannot be put there opens the reply, before the link, in the words of the one who asked, and
  the reply does not call the page ready.
