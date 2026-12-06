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
- A cause a reply names is a change that a source shows happened between the time without the
  effect and the time with it, such as a log line, a file's date or the user's own words. A cause
  no source shows is called a guess, with the test that would settle it.
