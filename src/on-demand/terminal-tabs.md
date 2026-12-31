---
trigger: tool :: ^mcp__terminal__(open_terminal_tab|run_in_terminal|list_terminal_tabs|stop_terminal_tab)$ :: . :: context
---

# Terminal tabs

- The Terminal pane stands open beside every session of the app: the `usage` mod opens it once, the
  first time a window shows the session, and one the user closes stays closed. No session closes the
  pane or names it as left open.
- A Terminal tab a session opened closes with `stop_terminal_tab` and `close` true, once unused,
  before the reply. The tool refuses a tab the user typed in, such
  as one that took a sudo password, and ending its shell does not close it: the app keeps the tab in
  its saved list and starts a new shell in it when the session shows again. Tab 0, listed as the
  user's, is the app's and stays unnamed; before each reply of a session that ever opened a tab, on
  later days too, `list_terminal_tabs` shows what is left. A tab with something running, or one the
  user opened or typed in, the reply names, linked, and says outright that the session cannot close
  it and why, such as what still runs in it. Only a tab whose command should still be stopped is a
  step for the user. An idle tab, its shell back at the prompt, and another side pane left open are named
  in one line as left open with nothing running, and are no step, since closing them serves no
  need. The empty panel
  `close_pane` leaves goes with View > Hide Side Panel, clicked through System Events.
- A sudo prompt cannot open in a Terminal tab the user opened, tab 0 included: `run_in_terminal`
  refuses to type there. The reply that asks whether they are ready for the prompt says that it
  comes up in a new tab beside theirs, and names that tab's title.
- A script the user runs with sudo in a tab runs each of its pipelines once first without sudo on a
  file of the same shape, since the user cannot rerun a sudo step cheaply. Under `set -o pipefail`
  a pipeline that `head` cuts short ends the script with code 141, as the writer before it gets
  SIGPIPE: such a line turns pipefail off in its own subshell. A step that only root can take, such
  as a mount, runs first in a small virtual machine on a disk in the same state, with the kernel
  this machine runs, and the trial of the script stays until the real run has ended: any change to
  the script after its trial, a safety check included, runs there again before the prompt opens.
- A sudo prompt starts as the first tool call after the user's yes to it, and `show_pane` with its
  tab follows at once. When that call says no window shows the session, the prompt stays up, and the
  session reads the tab with a wait of 30 seconds and calls `show_pane` again after each read, until
  the tab stands in front, the password is typed or 5 minutes have passed, so the user finds the
  prompt in front on coming back to the session. Only after those 5 minutes does the reply come
  without it: it links the tab, says that it is not in front and that the prompt waits there with no
  time limit. The user's step there is the password alone, so that reply asks whether it is typed,
  never whether the script has finished or to watch the tab until it has: the session reads the tab
  to the script's end itself. sudo on macOS sets no time limit. On
  the CachyOS desktop `/etc/sudoers.d/passwd-timeout` lifts sudo's 5 minutes, and until
  `~/.claude/machine-setups.md` names that file, the reply there gives the 5 minutes instead. The
  session stops a prompt with `stop_terminal_tab` only when its script is no longer wanted. On the
  desktop a stopped prompt, like a wrong password, counts as a failed try for pam_faillock, which
  after 3 in 15 minutes refuses even the right password for 10 minutes, with the same "Sorry, try
  again". So before each new prompt there the session reads `faillock --user "$USER"`, and with 2
  tries in those 15 minutes it says in its reply when the oldest one drops out and starts nothing
  before then.
