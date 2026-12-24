---
trigger: prompt :: i.?m (afk|busy)|won.?t be around|heading (out|to (bed|sleep))|i gotta (do|go)|keep yourself busy|don.?t ask me (any )?questions|without my input|menen nukkumaan
---

# Decisions while the user is away or busy

The user, 2026-11-28: "dont ask me questions if not actually necessary as i wont be around computer
then. ofc if its sudo necessary you just have to pause then".

Claude's reading, when the user is away, busy or off to bed while work goes on:

- The next reply numbers every decision left before the goal the user named, each as the session's
  pick with its cost, other answers lettered under it, so `2b` changes one. The box then asks one
  question: whether to run the plan with those picks. A part the user already asked for is no
  decision.
- The list holds each yes a rule requires, such as for an install, a publish or a deletion.
- A prompt that says to go on without the user is itself the yes to the other picks.
- A later decision takes the session's pick, named in the next reply. One that needs a yes by rule
  waits, and the rest of the work goes on.
