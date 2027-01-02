---
trigger: tool :: ^Bash$ :: (perl|sed)[[:space:]]+(-[a-zA-Z0-9]+[[:space:]]+)*-[a-zA-Z0-9]*i.*[^[:alpha:]]s\|[^'|]*\|[^'|]*\|[^'|]*\| :: block
trigger: tool :: ^Bash$ :: (perl|sed)[[:space:]]+(-[a-zA-Z0-9]+[[:space:]]+)*-[a-zA-Z0-9]*i.*[^[:alpha:]/]s[#/|@,!{][^']*\\\\n :: block
trigger: tool :: ^Bash$ :: perl[[:space:]]+(-[a-zA-Z0-9]+[[:space:]]+)*-([a-zA-Z0-9]*i[a-zA-Z0-9[:space:].-]*0|[a-zA-Z]*0[a-zA-Z0-9[:space:]-]*i) :: block
trigger: tool :: ^Bash$ :: (perl|sed)[[:space:]]+(-[a-zA-Z0-9]+[[:space:]]+)*-[a-zA-Z0-9]*i :: context
trigger: tool :: ^Bash$ :: (perl|sed)[[:space:]].*[.](swift|rs|c|py|sh|js|ts)[[:space:]]*>[[:space:]]*[^[:space:]]+[.](swift|rs|c|py|sh|js|ts) :: context
trigger: tool :: ^(Bash|Write|Edit)$ :: requestSendPTP|gphoto2|set-quality :: context
---

# In-place edits with perl and sed

- A substitution run in place with `perl -i` or `sed -i` takes a delimiter that appears nowhere in
  its pattern or its replacement, such as `#` or `{}` for perl. A `|` inside `s|...|...|`, as in an
  alternation like `(127\.0\.0\.1|localhost)`, ends the pattern there: the substitution matches only
  part of the old text, leaves the rest in the file and reports no error.
- A replacement of more than one line, or of code, goes through the Edit tool, which refuses an old
  text that does not match exactly once, in place of a regex that replaces whatever it matches.
- After an in-place substitution in code, the file is parsed or built before the next step, such
  as `node --check` for JavaScript or the project's build, and its `git diff` is read. The test run
  or build that checks an edit stands after it in the same Bash call, joined with `&&`, or goes in
  the next message, since a refused edit does not stop the other calls of its message.
- A program that only reads a device or a service, such as a camera's settings over USB, holds no
  call that writes to it. One made from a program that also writes has each such call taken out,
  not skipped by a flag or an early return, and a search of its source finds none before it runs.
  In Swift a bare `return` runs the call on the next line.
- A setting a session writes to a device as a number, such as a camera's image quality over USB, is
  named in a reply or a note only by what a source or the device's own output shows that number
  does. Reading the same number back shows only that it was stored. The first thing the device makes
  under the setting, such as the first photo, is checked against the name before it is called set.
