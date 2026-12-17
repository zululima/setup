---
trigger: tool :: ^mcp__terminal__(open_terminal_tab|run_in_terminal|list_terminal_tabs|stop_terminal_tab)$ :: . :: context
---

# Terminal tabs

- A Terminal tab a session opened closes with `stop_terminal_tab` and `close` true, and the pane
  with `close_pane`, once unused, before the reply. The tool refuses a tab the user typed in, such
  as one that took a sudo password, and ending its shell does not close it: the app keeps the tab in
  its saved list and starts a new shell in it when the session shows again. Tab 0, listed as the
  user's, is the app's and stays unnamed; before each reply of a session that ever opened a tab, on
  later days too, `list_terminal_tabs` shows what is left. A tab with something running, or one the
  user opened or typed in, the reply names, linked, and says outright that the session cannot close
  it and why, such as what still runs in it. Only a tab whose command should still be stopped is a
  step for the user. An idle tab, its shell back at the prompt, and a side pane left open are named
  in one line as left open with nothing running, and are no step, since closing them serves no
  need. The empty panel
  `close_pane` leaves goes with View > Hide Side Panel, clicked through System Events.
- A script the user runs with sudo in a tab runs each of its pipelines once first without sudo on a
  file of the same shape, since the user cannot rerun a sudo step cheaply. Under `set -o pipefail`
  a pipeline that `head` cuts short ends the script with code 141, as the writer before it gets
  SIGPIPE: such a line turns pipefail off in its own subshell.
- A sudo prompt starts as the first tool call after the user's yes to it, and `show_pane` with its
  tab follows at once. When that call says no window shows the session, the user is in another
  session and reads the reply only later, after sudo has given up, so the session stops the prompt
  with `stop_terminal_tab` before its reply and asks again whether the user is ready for it. On
  the CachyOS desktop a prompt that times out or is stopped counts as a failed try for
  pam_faillock, which after 3 in 15 minutes refuses even the right password for 10 minutes, with
  the same "Sorry, try again". So before each new prompt the session reads
  `faillock --user "$USER"`, and with 2 tries in those 15 minutes it says in its reply when the
  oldest one drops out and starts nothing before then.
