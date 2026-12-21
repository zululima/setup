# Test steps and checks

Part of the `pull-requests` skill, whose `SKILL.md` says before which step to read this file.

## How to verify

These bullets follow the ones `SKILL.md` keeps under its own How to verify.

- Test steps for a change under review, the ones the session runs or gives in chat, end with the
  last check. No step switches the checkout back to the branch it was on before: the next review's
  checkout replaces the branch anyway, and where to go next is the reader's call. Automated checks
  come first, the verify command and then end to end, and the manual pass comes last, unless the
  user says otherwise: a failing spec shows before the slow part, and end to end never follows the
  manual steps.
- The automated part is two command steps, each one fenced block joined with `&&`, since each is a
  sequence that should stop at its first failure. The first, run in a tab of its own, fetches,
  switches to the branch, updates the submodules and starts the stack. A stack that has to be built
  before it starts, such as a static site's, builds in that first step too, joined to the start with
  `&&`, so one command gets the app up and no step builds alone. The second, in another tab, runs
  whatever the stack needs after a switch (a cache clear, a build), the verify command and the end
  to end run. Both run in a subshell that opens with `cd` into the checkout, as in `(cd
  ~/Projects/<repo> && git fetch --all --prune && ...)`, since the reader pastes them into a new
  terminal, which starts in `~`. The manual steps follow them.
- The reader of a verify step is at a terminal and pastes, so a step without its block sends them to
  look the command up.
- A command step needs nothing the session left on the machine, such as a container volume of
  installed packages or a build it ran, since a cleanup can remove it before the reader runs the
  step: the step installs or builds what is missing itself. A step that starts a server publishes it
  on the same port inside and outside its container, so the address the output prints is the one the
  reader opens, and no step tells the reader to ignore an address the terminal prints.
- A session that works in a worktree of its own detaches it from the PR's branch, with `git switch
  --detach` there, before the reply that hands over the steps or the PR: git refuses to switch the
  reader's checkout to a branch another worktree holds, so the first step fails.
- A command step that runs for minutes, such as the second, ends after its subshell with a
  notification that says how the run went and brings the reader's terminal to the front when
  clicked, so the reader can work elsewhere meanwhile: `(...) && m=passed || m=failed;
  terminal-notifier -title 'PR <n>' -message "verify and e2e $m" -activate com.apple.Terminal ||
  printf '\a'`. The `&&` and `||` let it fire on a failure too, the id is Terminal.app's unless the
  reader uses another terminal, and the bell stands in where `terminal-notifier` is missing.
- A command step that checks something prints `ok` itself when all is as it should be, and otherwise
  what is wrong, such as the names found or the status it got, and the step's text says that it ends
  with `ok`. The reader compares no output by eye: no list of names against one in the step, no
  status code, and no last line of a tool such as `docker build`, which differs between versions and
  machines. A check that is a command's exit status ends with `&& echo ok`, a search for what should
  be gone with `|| echo ok`, and a single value is turned by the command itself, as in `| sed
  's/^404$/ok/'`. The long step's notification is that word for it.
- Manual steps follow the screen. Before writing one, open the component or the running page and
  take the order of fields and clicks from it, so a dialog that shows type, then name, then company
  is filled in that order and never in the order the step's purpose brings them to mind. Items a
  step names from a list on screen, such as the rows a search leaves, come in the order the screen
  lists them. Every control is named by the label the reader sees, in bold, in the locale the app
  renders (the catalog's `msgstr`, or the `msgid` when that is empty), never by what it does for the
  flow: click **Add item**, search for `C` and click its card, not "pick an item"; the row's
  **Delete**, not "remove it". A verb alone never stands for a control. When a label is on more than
  one control, say which: the row's, the dialog's, the bottom bar's. One action per sentence,
  followed by what the reader should now see, and two actions that each trigger the same thing get a
  sentence each, never "both ask too". The same action on several controls of one kind in a row,
  such as the days of a week picker, is one action with one verb: click **Mon**, **Tue** and
  **Wed**, never a sentence or a verb for each. Test data the reader creates gets the shortest name
  that works, a, b, c or 1, 2, 3, never a prefix such as the PR's number, unless a screenshot or
  recording of that step shows other data: then the step has the reader type and pick exactly what
  the picture shows, so the screen matches the picture. A step that searches by name says what to
  type and uses the shortest string the seed data does not contain, checked with a search in the
  grid first. A value the reader types that is hard to keep in mind, such as a number sequence, an
  ID or a long name, goes in a `text` block of its own under the sentence that types it, so the
  reader copies it with one click, while a short word such as `a`, `herv` or `company1` stays
  inline. Every value the reader types stands in inline code wherever a step names it, so it reads
  as data to enter and never as a word of the sentence: type `a` in **Name**. Bold stays for the
  labels on screen alone. Every action the reader takes is written down, also the ones that feel
  obvious: copy the address before pasting it, open the new tab before pasting into it, log in again
  after logging out. A step never relies on something the reader has not been told to do. A step
  that opens a page gives its full local address, such as `http://localhost:3000/items`, in a `text`
  block of its own under the step, never the page's name alone and never inline, so the reader
  copies it in one click instead of hunting through the navigation. Steps run in the order their
  data needs, deletions last. A step that uses a seeded record says it comes from the seed and what
  to type to find it. Where the screen shows a stand-in, such as placeholder data, a mock or an
  unwired part, or a part that ignores the step's input, the step says so. A limitation found while
  building goes into its step, not only into the reply.

## Sites in more than one language

- A PR on a site served in more than one language, and its staging link, are handed over only after
  a drift report over the whole built site that compares every language version with the source one,
  run again after each push that changes what a language version serves. The report lists each page
  one locale builds and another lacks, each internal link to a path the build did not produce, each
  menu, footer and social link one locale has and another lacks, and each visible text, `alt`,
  `aria-label`, `title` and JSON-LD value still in the source language, text the content system
  supplies, such as job titles, included. A difference the request settles is fixed before the
  handover, and one it does not is asked. One the PR keeps on purpose, such as a title the content
  system holds only in the source language, is named once in the reply, with what the report could
  not check, so the user does not find it on staging. A subagent that does the work runs the same
  report over the whole site and hands it back with its diff.
