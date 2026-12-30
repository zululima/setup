---
name: pages
description: Pages and documents read in a browser, such as an HTML page, a schedule, a project's README, CLAUDE.md or docs or a Markdown doc on GitHub: where they go, the one-screen check at 1440x730, answers folded under questions and warnings of a known date. Load before making or changing such a page or document.
---

# Pages

- A request for an HTML file or page gets a local file in `~/.claude/pages/`, never `~/Downloads` or
  a published Artifact, whatever the Artifact tool's description says about pages and apps: the user
  reads it in their own browser, which remembers its address, and nothing goes to claude.ai. An
  Artifact is published only when the user asks for one by that word.
- A page the user opens from a local server, such as a labelling or review page, gets that server
  started detached, as `nohup <command> > <log> 2>&1 & disown`, never with Bash's
  `run_in_background`, whose task ends when the session restarts and takes the page down with it.
- A page meant to be taken in at a glance, such as a schedule, a roadmap, a status page or a whole
  README, fits one MacBook screen without scrolling: a table or columns in place of a long list, and
  one line per row or bar. Check it, and every other page a session makes for the user to open in a
  browser with a viewport screenshot at 1440x730, about the browser area of a 13-inch MacBook Air,
  taken as the page first opens, unscrolled, with the site's own header above the content, never
  after scrolling the content into view and never with a taller or full-page one alone. In Claude in
  Chrome, whose `resize_window` sizes the whole window, that is the window sized until
  `window.innerWidth` by `window.innerHeight` is 1440x730. A change to a page's title or icon is
  checked as a browser tab shows the two side by side, drawn on a canvas from the page's own title
  and icon where Claude in Chrome's marker hides the icon, since a mark in both shows twice. A whole
  README is the one exception: its last line shows with its tab bar on GitHub 140 pixels below the
  window's top, where a scroll down to it stops with the end of the file list still in view, so the
  top of the tab bar and the bottom of the last line are at most 590 pixels apart. On a page the
  user works through, the first screen reaches what they act on first, what stays in view sits at
  the side or in a thin bar, and a part they call too long gets shorter, not folded behind a toggle.
  On such a page the controls one item is worked with, such as Play, a check mark and a text box,
  stand side by side, with nothing the user only looks at, such as a waveform or a time, between
  them. An item carries a letter or a number only when the user has to name it somewhere else, such
  as in chat, and loses it once the page saves the answers itself. Text a page shows the user to
  read, such as the examples beside a review row, is never cut at a character count: it shows whole,
  and a list too long for that picks fewer or shorter items. A page the user answers on keeps each
  answer by the item's own id, and a new or shorter version of it, at the old address or a new one,
  shows every answer given on the earlier one. A shorter list of what to check holds only items
  something flagged, each with the reason it is there. An item asks what one answer settles: a word
  whose form changes with its use, such as a translation of Search as a verb or a noun, is asked on
  a string of each doubtful use, never as one word for all of them. A term the user answers with a
  new word comes back as one row for each string that uses it, with the word in the form that string
  needs, since a language such as Finnish inflects it differently in each; a term the user accepts
  adds no rows. An item about past work, such as whether a claim about an old session holds, asks
  what the page itself shows, and its question says so, since the user does not recall most past
  sessions; an answer stands for an item whose shown part does not settle it. A document modelled on
  another keeps its page size and page count: a copy of a one-page A4 landscape PDF is one A4
  landscape page, never a page stretched to fit the content.
- Questions a reader answers, such as those of a quiz, a practice exam or an exercise, each fold
  their answer in a collapsed block under the question, `<details>` in Markdown and HTML, so
  reading the questions shows no answer: a toggle that hides a spoiler, not one that shortens a
  long part. Content that stops holding on a known date, such as exam material before a new exam
  guide takes effect, gets a warning that names the date and what changes, above the first step,
  question or list of every page that content reaches, as a `> [!WARNING]` alert on GitHub, never
  only as a sentence inside a step or an intro. A page held to one screen that the warning would
  push past it stays on one screen and names the date in a sentence of the step it concerns.
- A project's CLAUDE.md holds what Claude runs, such as build, test, verify, install, launch and
  logs, and the rules the code follows. One-time manual setup goes in a doc under `docs/` that
  CLAUDE.md or AGENTS.md indexes. The README says what the project is, shows its parts and every way
  to use or try it, and holds no prompt to paste into Claude Code that gets someone started with the
  project or installs it. A prompt stays only where Claude Code itself runs the tool, such as a
  practice exam that Claude Code asks.
- A page or document a session writes, such as a README, states as fact only what a source in the
  session shows: the user's words, a log, the code, or the page of a project it names. A reason no
  one gave stays out, and a claim about another project, such as whether it is still maintained, is
  read from that project's own repository or page in the same turn.
