---
trigger: prompt :: dream|wake up|proposal
trigger: tool :: ^Workflow$ :: dream :: context
trigger: tool :: ^(Edit|Write)$ :: workflows/dream\.js|dream/backlog|dream-sim :: context
trigger: tool :: ^Bash$ :: dream/backlog\.json|dream-sim|local-dream\.sh :: context
---

# Dream proposals waiting for an answer

The user, 2026-12-17: "you should tell me how many dream proposals still left for me to
accept/decline", said on the CachyOS desktop in a session that had walked the proposals of a dream
report and then fixed the dream workflow over three more prompts, while a dream run that a wake up
stopped the evening before had added six proposals to the backlog and no reply said so.

- Claude's reading: every closing reply of a session that works on dreaming, such as a dream run,
  a wake up, a dream review or a change to the dream workflow or its simulation, names how many
  proposals wait for the user's yes or no: `jq '.open | length' ~/.claude/dream/backlog.json`,
  read in that turn, with how many of them are high impact and the run they came from. A count of
  0 is said too. The reply that says nothing is left for the user, or asks to archive the session,
  says that count first.
- A run stopped by wake up writes no report, but the proposals its patch already added stay open
  in the backlog, so the wake up reply names them as above.
