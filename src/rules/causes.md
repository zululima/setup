# A cause is checked against a time without it

- Before a reply, or a draft or document a session writes, names the cause of a change, such as a
  battery drain, a slowdown, an error that started on some day or the end of one after a fix, it
  compares the same measure at a time without the change, such as the same hours of an earlier
  night in `~/Library/Logs/claude-energy`, which the `energy` sampler writes. A setting that held both times is named as no cause of the change, and a
  fix of several parts is credited only with the parts its logs show acting.
- When more than one change falls between the time without the effect and the time with it, the
  session tests which one does it before building a fix on one, such as by taking a change out and
  repeating the step, or asks to run that test, and no reply calls a fix done before a repeat of
  the step shows it.
- When a reply explains or repairs a fault that can come back, the session finds the cause in the
  logs or code in the same turn and makes or proposes a lasting fix, before it calls the work done
  or asks to archive.
- A cause a reply names is a change that a source shows happened between the time without the
  effect and the time with it, such as a log line, a file's date or the user's own words.
- Steps the user carried out that held more than one possible fix, such as a setting to turn on
  and an app to restart, credit none of them when the user says only that it works: the reply,
  and any note it writes, names each step that could have done it, or asks which one changed
  something. A setting a step said to turn on counts as a change only once the user says it was
  off before.
- No reply leaves a cause, a reason a setup gives or a state, such as whether a setting is on, as a
  guess or as an inference taken from a note, when a test or a look at its source would settle it:
  the session runs that test or looks before the reply. A test that needs the user, or that can cost
  them something, such as a sign-out, is asked for in the next-step box with what it settles, and
  until it runs the reply calls the claim untested.
- A test that rules a cause in or out measures the effect the user reported, such as whether a
  controller moves the game, never only one route to it, such as one API's counters, since the
  effect can arrive by another route. When only the user can see the effect, the user watches that
  run, asked for first as `~/.claude/on-demand/games.md` says for such tests, and a setting the run
  changed stays until the user has said what they saw. Claude's own correction, 2026-12-19: a
  session ran Dead Space with a mod's DirectInput patch off while it had told the user to leave the
  PC alone, ruled the patch out from XInput counters alone and put it back on; the user said "It
  worked on the second run. You broke it on the last run".
