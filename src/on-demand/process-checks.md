---
trigger: tool :: ^Bash$ :: (^|\\n|[^[:alnum:]_./-])(pgrep|pidof|ps)[[:space:]] :: context
trigger: tool :: ^Bash$ :: hooks/windows[.]sh :: context
---

# Whether an app is running

- A check for a running app or process, such as `pgrep`, `pidof` or `ps`, runs with the sandbox off.
  Inside it the command sees no process outside its own sandbox, so an app the user has open comes
  back as not running. A reply, a script or a question that rests on an app being closed, such as a
  sudo prompt for a package swap, comes only after such a check found another process known to run,
  such as the user's own shell, in the same call.
- A list of windows, such as the one `~/.claude/hooks/windows.sh` prints, never shows that an app is
  closed: an app runs on with its window closed or hidden and is then missing from the list.
