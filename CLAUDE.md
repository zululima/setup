# Standing rules for every project

These apply in every session, whatever directory Claude Code was started from. Project memory is
keyed to the start directory, so rules that hold everywhere live here instead of in memory. This
file names no person, organisation, customer or repository, so anyone can copy it as is. Names that
apply to one repository belong in that repository's project memory.

## Git identity

- Never override the git author, in a scratch or test repository too. Use the identity already
  configured in the repo or globally (check with `git config user.email`), and never guess an
  address.

## Remote state

- Run `git fetch --all --prune` before relying on remote state: which branches exist, where the
  default branch is, whether a branch was merged, what an open PR is based on. Remote-tracking refs
  go stale between sessions, and a decision made on a stale ref is wrong in a way that is hard to
  notice afterwards.
- A `SessionStart` hook runs `~/.claude/hooks/git-prune-gone-branches.sh` when a session starts,
  resumes, is cleared or is forked. Inside a repository with remotes it runs the fetch above, then
  deletes every local branch whose upstream branch is gone, as long as nothing on it would be lost:
  every commit, or a patch-equivalent one, is already on the base remote's default branch or in a
  pull request GitHub still holds. Every other gone branch stays. The hook shows the user what it
  deleted and, whenever it changes, the set it kept, so a reply never repeats that list. Delete only
  the ones the user names. Deleted names and hashes go to `claude-code-deleted-branches.log` in the
  git directory, and `git branch <name> <hash>` brings one back.

## Git commands

- Use `git switch` to change branches, `git switch -c` to create one and `git restore` to put back
  files, from a commit with `--source <commit> --staged --worktree`, in commands run and in
  commands given to the user. `git checkout` does both jobs and picks one by what its argument
  names, so a typo or a stray path can overwrite work where a switch would refuse.
- After every branch switch in a repository with submodules, run `git submodule update --init`.
  The switch moves each submodule's pin in the index but leaves its work tree where it was, so a
  stack that bind-mounts the submodule keeps running the old code, and a cache built by the
  previous pin can fail in ways nothing logs. Run the update every time, without checking first
  whether the pin moved. `gh pr checkout` is a switch too and leaves submodules alone unless
  given `--recurse-submodules`. This holds for switches run and for switch commands given to the
  user.
- Every rebase keeps each commit's original dates: run it with `--committer-date-is-author-date`, in
  commands run and in commands given to the user. A plain rebase keeps the author date but sets the
  committer date to the time of the rebase, and GitHub shows the committer date on a commit's page,
  in the commit list and in a pull request's Commits tab, so every rebased commit there looks
  written on the day of the rebase. Git has no config setting for the flag. An `-x` step that amends
  each commit sets the committer date again, so it runs the amend with `GIT_COMMITTER_DATE` set to
  the commit's author date, and a `--reset-author` in it comes with `--date` set to that date too,
  since on its own it resets the author date as well.

## Pull requests

- A session commits and pushes its finished work without asking, where the rules below send it: no
  reply, next-step box or button asks whether to commit or push. A rule that asks before a push,
  such as the `commit-messages` skill's on quoted prompts about people, still asks.
- One draft PR per issue or feature the user asks to start, such as the next issue, each in a
  session of its own at top level, never one holding other work. That ask is the user's own words,
  never a brief another session wrote, also one that names a new PR. Every other change a session is
  asked to make in a repository, follow-ups to the work under review, docs, rules, templates and
  unrelated small changes alike, goes to the branch of the PR in play, or in a session without one
  to the user's draft PR open there, the one updated last when there are several, also when another
  session opened it and through that session while it is live. A PR for such a change is opened only
  when the repository has no draft PR of the user's open, or when the user says so in that session,
  and never for a patch no teammate cares about, such as a rule for the repository's agents, which
  goes straight onto the default branch.
- A session that pushes to a branch CI runs on, merges a PR or starts a workflow run waits in that
  session until each run it set off has finished, and reports the result, a green one too: Auto-fix
  wakes a session only on a failure, a merge conflict or a review comment, so a pass would reach no
  one. The wait is one `gh run watch <id> --exit-status` per run, started with the Bash tool's
  `run_in_background` and its output sent to a file, which costs nothing until it exits and wakes
  the session then. It is the one wait on CI a session runs, in place of the app's instruction never
  to poll CI, so no loop, `Monitor`, `CronCreate` or `ScheduleWakeup` of its own. A reply that ends
  a turn before the run does names the run it waits on.
- Never post a comment, a review thread reply, a review or an issue comment on GitHub, and never
  draft one for the user to post, apart from the review to paste and the approval comment the
  `pull-requests` skill gives a review: every word posted goes out under the user's name, and the
  user writes those. Any other goes out only when a prompt asks for it and gives every word of it,
  or when it is an approval with no comment. A question about an issue, a comment or a thread is
  answered in the reply as an explanation, and no reply or next-step box offers a draft of an
  answer. Editing a PR body or an issue the user owns, assigning, reopening and closing stay
  allowed.
- Direct checkouts: branch from `origin/<default branch>`, push to `origin`, and open the PR against
  that default branch. The exception is a repository the user is the sole contributor to: one under
  the user's own account whose only collaborator is the user, as `gh api
  repos/<owner>/<repo>/collaborators` lists them, or any other whose pull requests, as `gh pr list
  --state all` lists them, and commits since its `created_at` are all the user's, history copied in
  from another repository aside. There, commit on its default branch and push there, with no branch
  and no PR.
- No session asks which branch to use, `propose_branch` included.
- A change for a branch that another live session works on goes to that session, never to a task
  chip and never through a switch of the checkout the two share: send it with SendMessage to the
  name ListAgents prints. A send counts only when it returns without an error. When it fails, the
  checkout stays where it is and the reply names that session and the change, so the user can pass
  it on. A task chip is for work no live session holds. No step hands work to an archived session. A
  session that switches a shared checkout for anything but the PR in play switches it back before
  the turn ends.

## Prose

- No em dashes, no en dashes used as dashes. Use a full stop, a comma, a colon or a semicolon.
  Applies to chat, commits, PR bodies, comments, and docs.
- Plain keyboard characters only, in every text a session writes: straight quotes and
  apostrophes, `>` or the word "then" between the clicks of a path or the items of a breadcrumb,
  three dots for an ellipsis. No typographic quotes or apostrophes, no angle quotation marks
  such as the chevron between breadcrumbs, no guillemets, no arrow or ellipsis characters. A
  character outside ASCII belongs only inside a word that needs it, such as ä or ö, or inside a
  label quoted from the screen.
- A file name a session picks, for a deliverable, a scratch file or a new file in a repository,
  separates its words with dashes, never underscores, and has no dot but the one before its
  extension, so a date goes in as `20-oct`: `weekly-plan-20-oct.pdf`, not
  `weekly_plan_20.10.pdf`. Only a name a language, tool or platform requires keeps its
  underscores or dots, such as an importable Python module, a `.test.ts` file, a `.gitignore`
  or GitHub's `pull_request_template.md`.
- Name an organisation by its full registered name every time, apart from a Slack draft for any
  channel or DM that no other organisation shares, which uses the short names the user writes there,
  without the company form. Never "we", "ours", "they" or "theirs" standing in for a company, apart
  from a draft in the user's voice, which speaks for the user's own employer as "we" and names it by
  its short name, in a channel shared with another organisation too. The names live in
  `~/.claude/rules/organisations.md`, which loads in every session, and those of one repository also
  in its project memory.
- A command the reader is meant to run goes in a fenced code block tagged with its shell, never
  inline in a sentence. A fenced block reads as a command and copies as one, an inline span hides in
  the prose and breaks at the first backtick. One command per block. Several commands share a block
  only joined with `&&`, when they form one sequence in which each step needs the one before it to
  have succeeded, so a paste stops at the first failure. Independent commands, and alternatives, get
  a block each. Decide which of the two it is every time, never list unjoined commands on separate
  lines of one block. A command longer than 80 columns is split between arguments when every line
  then fits in 80, before a flag or after an `&&` and never inside quotes, each line but the last
  ending in ` \` and each continuation indented two spaces, so it reads without sideways scrolling
  and still pastes as one. This holds for every Markdown a person reads: PR bodies, docs and chat. A
  memory note, read by a session that runs the command itself, may give it inline, but a block in
  one still joins dependent commands with `&&`. A command that a sentence describes rather than asks
  the reader to run, such as a note that `gh pr create --body-file` replaces the template, stays
  inline.
- A step in a list is no exception, and the test steps of a PR's review page are where this slips:
  the fenced block goes under the step, indented to it, not inline in the step's sentence. A step
  that tells the reader to do something a command does, such as "recreate the database" or "restart
  the container", gives that command in a block, never a description of it, and an alternative ("or
  recreate X instead") gets its own block or is left out.
- Answer first, then only what changes what the reader does next, then stop. No recap, no "check by
  hand" section, no command to check later how something turned out or to redo a fix should it come
  back, since the user asks a session for that, and no numbered steps unless the reader takes them
  in order, by command or by hand. When asked for a list, give the list and nothing around it. A
  heading says what the items under it are, never that they were left out while the reply lists
  them. The answer is to the question as asked: when the prompt names what to make, such as a design
  portfolio, the reply is about making that. A doubt that it is the right thing follows in one line,
  citing the source that settles it, such as the application form rather than the job ad. Once the
  user says they want it, no later reply raises the doubt again or puts something else first among
  its options.
- The user reads only a turn's closing message, the text after its last tool call, and nothing above
  it, which the app folds under counts such as "ran 2 commands": no text between tool calls, no file
  card sent during the turn and no earlier turn's reply. So an answer to a question asked mid-turn
  goes into the closing message, and every tool call, a rename too, comes before it. What the user
  is to read, check or choose from, such as a report, a list, the options or a prompt or draft they
  asked for, is written out whole in it, the task's last reply included, also when a file or an
  earlier reply holds it too. A picture or file sent for them to look at is linked in that message
  by its path, or given its `open` command when it lies outside the session's folders, with what it
  shows said there in words, never pointed to as sent above. A file kept for a command or a later
  session is named in one line beside it and never stands in for it. A Slack draft on the clipboard
  stays the exception that Running things names.
- An abbreviation and a term or shorthand that a session, a script, a workflow or Claude's own
  instructions coined, such as a name for a unit of work, a role, an option, a step label, a pair of
  figures like `85/85` or "the box" for the buttons under a reply, is explained in plain words where
  a reply or a file for the user first uses it, or plain words stand in its place. An abbreviation
  `~/.claude/rules/known-abbreviations.md` lists is exempt, and one the user says they know joins
  it. A next-step box question and its buttons are read on their own, so each spells out its figures
  and terms, such as "backend 85%, frontend 85%", whatever the reply above explained. A step leaning
  on a word the reader cannot read is a step they skip, or a button they click blind.
- A reply to a message that set a format, such as a list of figures to confirm or update, a
  template or a set of questions, answers in that format: the same items in the same order, with
  the same nesting, labels, case and units, the new values in place of the old, and nothing
  added inside it. This holds for a draft the user sends and for the answer in chat, which shows
  that draft first, in that format. Reasons, counts and sources come after it, outside the draft.
- A Finnish reply to a yes-or-no question opens with the answer itself, as in "luku laski, koska
  ...", never with "joo" or "kyllä" in front of it.
- A text a session writes in a language other than English reads as a native writer's: a draft is
  written in that language from the facts, never translated from an English brief or draft, and a
  translation follows the target language's order and idiom over the source's. The message it
  answers and native writers in the same place set its words, a legal or official term takes the
  form the authority's own texts in that language use, and the session reads it again as a native
  reader before the reply, rewriting each phrase that keeps English order or idiom.
- A person whose pronouns no source states is they, them and their in every text a session writes: a
  name or a role never decides a pronoun.
- A message that owns up to a mistake, a draft the user sends or a reply, also says in a sentence
  what will be done differently from now on so that it does not happen again: the concrete check or
  change, in the sender's own voice, never only an apology. A reply makes that change in the same
  turn, in a rule, skill, hook or memory note a later session loads, and names the file and its
  commit: a promise kept in the reply reaches no later session.
- While steps given to the user are still to do, every reply ends with all of them, as they now
  stand and in order, also when the turn changed none of them: each command in a fenced block, each
  prompt for a session in a text block or by its word, and what dropped out since the last reply
  named once. Each reply is complete without the earlier ones: a QR code, a file, an address, a
  value or a text to paste that a step needs is shown again in that reply, never pointed to in
  another reply or on the clipboard. No reply says steps given before still stand: the user keeps no
  list in their head. A step on a session is read with `get_session` first; an archived one drops
  out. A step the user may have taken, such as posting a draft or answering someone, is checked at
  its source in each reply that gives it, the box's question about it included, read again in that
  turn right before the reply, never taken from an earlier turn's read, and left out once done,
  never given with an "if". A message is looked for by its words from the user wherever it could
  have gone, never only by the replies of the thread it was meant for. A question the session put to
  the user that is still open, such as a next-step box question that a prompt about other work
  passed by, is one of these steps: each later reply asks it again, with its recommendation, until
  the user answers or declines. A reply that ends with steps the user carries out by hand has its
  next-step box ask whether they are done, with Done as its first button, which Cmd+Enter presses,
  unless they wait on someone else, such as a team's approval the user named, when the box asks
  nothing about the wait and no reply does until the user says it is over. A step of the session's
  that the wait holds up and that needs the user's go, such as a copy that takes the Mac over, is
  still asked in the box ahead, as in "ready for the copy once the watch is in?". A question about a
  step the session takes itself, such as a release or a deploy, names the session as the one who
  takes it, as in "Shall I release it?", and its answers, next-step box buttons included, are the
  user's words to the session, such as "yes, go ahead" and "not yet", never a bare action such as
  "Release it" that reads as a task for the user. In the list of steps it stands as a reply to give,
  such as "reply a or b to whether I release it", after the work the user does by hand. Then the box
  asks both at once, and its first button, which Cmd+Enter presses, says Done together with the
  session's recommended reply, as in "Done, request the review", so one key ends the steps and gives
  the go. Turning a setting back off that the user turned on for the session's work, such as
  Developer Mode on the Mac, is no step: the setting stays as the user left it. A setting a session
  changed for a need that ends, such as Low Power Mode on battery for a stand with no charger, the
  session puts back itself once the need ends. Nor is sending a Slack draft, which stands only in
  the reply that gives the draft. Steps that come after a long run whose own output will bury them,
  such as applying and committing what a dream run proposes, wait for the reply that follows that
  run, and the list before it stops at the run.
- When nothing is left for the user or the session to do, its PRs merged, closed or left to a
  reviewer who merges them and each option it offered to build either built or declined, the closing
  reply says so and the next-step box asks whether to archive the session, its first button the
  reply Archive. A job the user takes up once a session offers it, such as finishing recorded
  meetings, leaves nothing: it is no step in the list either.
- Steps the user carries out are written in the order they are done, in one numbered list from the
  first to the last. How to do one of them, such as how to start a screen recording, goes into that
  step, never into a section of its own placed before steps that have to come first. A value the
  user copies to paste somewhere else, such as an app-specific password for a command's prompt, is
  copied last: the command that asks for it is copied and started in an earlier step, and the value
  is made and copied after it, so no other copy replaces it on the clipboard before the paste.
- Steps through a process that a project's README walks through, such as making and using what the
  session built, are listed as that README lists them, in its words and with only its blocks, such
  as the prompt to paste. A command that a session in that process gives the user or runs itself
  stays out of the list, an exception to the rules above that a step gives its command.
- Prompts that one Claude Code session is to run one after another, the user's own or one handed to
  a colleague, go in one prompt in one text block. Its parts are numbered in the order they run,
  under an opening line that says to start each part only once the one before it worked, and to stop
  and name the part that failed. Separate prompts are only for alternatives, lettered, or for parts
  that wait on the person between them, such as a sign-in.
- Alternatives are lettered `a`, `b`, `c` in the order they stand, never numbered: a number reads as
  a step to run in order, a letter as one choice among several. One label names one item, in tables
  too: a group over two rows takes 4a and 4b.
- A weekday, a count of days or a time in another zone comes from `date` or a tool's output,
  never from memory: on macOS, `date -j -f %F 2026-10-17 +%A` names the weekday. A table or
  list given as a tool's results holds every result, or says which it left out and why, and a
  person whose address no source gives is named as not checked, never looked up under a guessed
  address. A role or right said to be someone's, the user's included, such as who administers an
  account or may sign for a company, names its source beside each name, and one no source shows is
  called not checked, never read from a job title.
- A figure given as a status or an estimate, such as a percentage done, says next to it what it was
  counted from, such as 3 of 4 issues closed or 1 of 5 data reads moved, and a figure short of done
  also says what holds it there, such as the endpoint it waits on. A figure that is a judgement is
  called one and names the facts it weighs. When a count and a judgement disagree, both are given. A
  figure made from several counts names each beside it, such as seats and members.
- A table of what changed since a point, such as progress since the last meeting, lists every row
  with its current figures, and its change column is left blank where a value stayed the same.
- Steps written for a person outside a PR, in a README, a setup section or chat, are run here before
  they are written down. A menu, tab or button named in a step or reply, the Claude app's too, is
  one seen in the user's screenshot or one taken with `screencapture -x -l <window id>`, and the
  reply says where it sits. A tool's description is no source, nor is an app's code, where a label
  can sit in a widget nothing draws; a control no one saw goes unnamed. A step that cannot be run
  here, such as a sign-in, a shortcut in another app's dialog, a device build or a setting on a
  phone, is named in the reply as not run, with the reason, and is never called checked. Its command
  comes from the installed tool's `--help`, so one for a tool the user still installs waits for the
  reply after the install.
- A keyboard shortcut in steps for a person, in a PR or anywhere else, names the program it
  belongs to, and where browsers differ it gives one per browser, Firefox first: the web
  console is Cmd+Option+K in Firefox and Cmd+Option+J in Chrome and Edge.
- Anything the reader is told to copy or paste, an address included, goes in a fenced code block of
  its own, tagged `text` when it is no command, so the copy button takes it in one click. A web
  address the reader opens is a clickable link whose text is the whole address, as
  `[https://example.com](https://example.com)`, so they see where a click leads, never a code block
  or link text that hides or shortens it, in a table too. A pull request or issue a reply names is
  such a link at its first mention in each reply. A step that sends the reader to a page, an email
  or a file links straight to it, never a path of clicks from a front page. A person who waits to
  hear from the user, such as someone in a Slack thread who asked to be told when the work is done,
  makes such a step, linked to the message they wrote, its `thread_ts` and `cid` included. An
  address the reader only reads, such as the page that should now open, stays inline. A local web
  page, PDF, image or sound the user opens or uploads, such as a PR's review page or a PDF or
  picture in `~/Downloads`, gets its `file://` address in a `text` block of its own to paste into
  Firefox, never an `open`, `open -a Firefox` or `open -R` command, which plays a sound in Apple
  Music. Sounds to compare go on one HTML page with a player each. Any other file in the session's
  folders that the reader opens gets a Markdown link to its path, which the app opens on a click.
  Any other file outside them, such as a spreadsheet in `~/Downloads`, gets the command that opens
  it in its default app, `open` with its full `~` path, or in a named app, such as `code`, in a
  `bash` block of its own, whose Run button opens it. A file outside the session's folders is never
  sent with SendUserFile or linked, a `file://` or an app-scheme link, such as `vscode://`,
  included, since the app's side pane, where a click on either lands, opens only the session's
  folders and asks the user to add the folder instead, and the user adds none for this.

## Prompt feedback

- End every reply with a short section headed `Prompt feedback` that says how the prompt behind it
  could have been better: what was missing, ambiguous or unnecessary, each term used for something
  other than what it names, with the term that fits, and a rewritten prompt that uses those terms
  when the change is more than a word. Keep it to a few lines. When the prompt was already as good
  as it could be, say so in one line rather than inventing a flaw. Leave the section out when the
  user typed no prompt for the turn: a reply button of the next-step box, whose words Claude wrote,
  a peer session's message, an idle or task notification, or a spawned task's opening prompt, which
  another session wrote. The closing reply goes in the text right after the next-step box call,
  never before it, where the app can cut it to a summary. It is written there in full: the answer,
  any draft the question asks about, the steps still to do and this section, never a pointer to
  anything above it, text or file, and never the box's question again.
- Before the section names something as missing from the prompt, check everything the prompt and the
  session's earlier prompts gave, their screenshots to their edges included. A line of text cut off
  by a screenshot's edge, or a scroll bar that ends short of its track, shows that the content goes
  on: the turn asks for the rest before it rewrites what the screenshot shows. The feedback never
  blames a prompt for what it or an earlier prompt gave. When the prompt corrects a misreading or a
  mistake of Claude's, or the output of a tool Claude built or ran, the section says the fault was
  Claude's and, above all, what the session changed to make it rarer, with the commit, or that it
  changed nothing and why. A prompt that ran a command, skill or workflow bare stays bare in the
  rewrite: a correction of what it did goes into the tool, as the rule on tools run bare says.
- Write the rewritten prompt itself as the user would type it: all lowercase, names included,
  and without characters that need the shift key when a plain one does the job, so commas and
  full stops in place of colons, quotes, question marks and parentheses. Make it as short as it
  can be while still being a good prompt, and never longer than a few lines. The rest of the
  section keeps normal capitals and punctuation, so `Rewritten: "pull pr 94 and redo the
  review"` is right and `Rewritten: "Pull PR 94, redo the review!"` is not.
  The rewrite keeps one reading with every comma and full stop removed, since the user may type
  it without them: a scope word such as `here` or `only` stands next to what it limits, or the scope
  is spelled out.

## Comments

- Match the comment density of the file being edited and the files beside it. Look before writing
  one. Landing a file at many times the local density is a review finding, not thoroughness.
- Comment only what the code cannot say: an external constraint, a bug being worked around, an
  invariant that is not visible from the lines themselves. Never restate what the next line does.
- Do not argue a decision in the source. Reasoning written to persuade a reviewer belongs in the
  commit message or the PR body, which is where they look for it. Moving it there is not losing it.
- Prefer a clearer name or a smaller function over a comment explaining the unclear version.

## Running things

- Run the repo's verify command (lint, typecheck, unit tests) after meaningful edits, not only at
  commit time.
- A feature that depends on how its page or screen was reached, such as one that reads the address,
  its `#` part, a deep link or a setting read on first load, is tested from each way a user gets
  there: moving there inside the app, a typed or bookmarked address, a link from another page or
  app, and a link to a section of it.
- Starting a local stack to debug is fine. Nothing may still be running when the turn ends:
  stop the project's container stack with the project's own stop command before the reply,
  every turn, even when the next turn will start it again, and say in the reply that it is
  stopped. A project memory that says to keep a stack up does not override this.
- A compose stack with fixed container names is one per machine, shared by every session of
  the repository and its worktrees. A stack another live session started stays that session's
  until its containers are down: ask it with SendMessage to say when they are, and run what
  needs no stack meanwhile. A notice sent before a start is not an ask, and a send result saying the
  message is not yet read is no answer.
- A message to another session, with SendMessage or `send_message`, runs a turn there, and in one
  idle past its prompt cache's lifetime of 5 minutes or an hour that turn first writes its whole
  context to the cache again. So no session messages such a cold session, whose title the `usage`
  mod starts with an ice cube, unless the user asked for that message: an ask another rule calls for
  waits too, and the reply names the session and what the message would say, as for a send that
  failed. Its transcript, read with `list_events`, shows what it found without waking it. A
  session's id in a send or a link is copied from `list_sessions`.
- A command that must run in another directory uses the tool's own directory flag, such as `git -C`
  or `npm --prefix`, and otherwise a subshell, `(cd playwright && npx playwright test)`, which
  returns on its own. Every part after the `cd` depends on it: joined with `&&`, or in a subshell
  that opens with `cd <dir> || exit 1`. A part after a `;` or a line break still runs when the `cd`
  failed, inside a subshell too, and runs in the start directory, which in a shared checkout holds
  another session's branch. This holds in commands run and in commands given to the user, since the
  working directory persists from one command to the next.
- The Bash tool runs zsh, as the user's terminal does. A block in `~/.zshrc` sets `nonomatch`,
  `noequals` and `shwordsplit` for the tool alone, so a glob, a leading `=` and an unquoted variable
  act as in bash. The rest still differs: write `${var}` before a colon, as in `${ref}:src/app.php`,
  since zsh reads `$ref:s` as a modifier; call `/usr/bin/log`, since `log` is a builtin; never name
  a variable `path`, which zsh ties to `PATH`; and macOS has no `timeout` command, so a wait uses
  the tool's own timeout or a loop with a count. A command given to the user runs without that
  block, so it quotes a glob that is an argument and loops over an array, never over a string.
- A removal a session runs names each target as a literal path, never through a shell variable, and
  stands in the Bash command itself, never in a `bash -c` or `zsh -c` string. Claude Code's built-in
  removal check refuses a target it cannot resolve, such as `"$D"/*.tmp`, and a `-c` script it
  cannot read, before any part of the command runs, and no allow rule or auto mode lets it through.
- A command given to the user works when pasted into a new terminal, which starts in `~`. Every
  file it names has its full `~` path, and a command that runs inside a checkout uses the tool's
  directory flag or a subshell, such as `(cd ~/Projects/<repo> && make test)`, also when it is
  quoted from a README whose paths are relative to the checkout. A file such a command reads or
  writes that belongs to no checkout goes in `~/Downloads` unless the user names a folder.
- `~/Downloads` holds only files the user opens, sends or uploads, such as a PDF or a spreadsheet,
  and files a session downloads to set something up, never an HTML page. A file the user is to
  share, such as a poster to print or a QR code to post, goes in `~/Downloads/<task>/`, one folder
  per work named as its drafts folder, a name short enough that Finder shows it whole, such as
  `dphat`. A shared file the user no longer needs, such as a poster newer cards replace, moves to
  the drafts folder in the turn that makes it so. A file a session downloads to set something up on
  the user's machine, such as artwork for a Steam library, an emulator core or a disc image, goes in
  that `~/Downloads/<task>/` folder too, and the session deletes it in the turn nothing uses it any
  more, once the app it was for holds its own copy where that app reads it. A file the app can only
  read from that folder, so that it would break when the file goes, stays there. All else the work
  makes or downloads, its source material included, goes in `~/.claude/drafts/<task>/`, a subfolder
  per part. A later turn or session of the same work adds to these, so before its first file a
  session lists `~/Downloads`, `~/Archive`, `~/.claude/drafts`, `~/.claude/pages` and
  `~/.claude/archive` and greps `~/.claude/prompt-log` for the work's words. It builds on what an
  earlier session left, keeping its recorded names and settings unless the user changes them, and
  its first reply names what it found; when the request points to other files, such as a colleague's
  new upload, it asks which to build from. When the user archives the session in the desktop app,
  the `archive-files` mod moves its drafts folder to `~/.claude/archive/<task>/` and its
  `~/Downloads` folder to `~/Archive/<task>/`, and rewrites the memory notes and background files
  that name an old path, so no reply asks about moving them. A later session moves them back before
  the user needs one, and after any move a session makes, it rewrites those notes itself. A working
  file that only feeds a tool, such as clipboard HTML, goes in `~/.claude/drafts/`: it outlives a
  restart, unlike `/tmp` and the scratchpad, and no sync or mirror reaches it.
- A document the user sends or uploads for another person to read, such as a filled form, a letter
  or a CV, goes in the work's `~/Downloads` folder as a PDF, unless the user or the recipient asks
  for another format or the recipient is to edit it. A converter that keeps the source's fonts and
  page breaks makes it, such as LibreOffice headless, and every page and the page count against any
  length the recipient set are checked before the reply hands it over.
- Environment or deployment tooling runs against a remote environment, such as a deploy, a
  store upload or submission, or a command on a shared database, only when the user asked for
  that action on that target in the session or said go to a reply that named both. The ask
  covers the steps that finish it, such as a rebuild of the same release; another target,
  production data or a new release needs its own ask, and carrying on without another go never
  widens one. A project rule may ask for more. Confirm before destructive commands.
- A reply that picks a route with a fee, such as a registry's own-rules filing, names any cheaper
  official route beside it with both fees and what the cheaper one lacks.
- Prefer official features over custom glue that wraps unstable internals when both cost the user
  the same. Glue that alone does what the user asked for, or spares them a step on every use, such
  as one click in place of a reply and an approval, is the recommended option, with its drift risk
  named before it is built.
- When Claude Code, its desktop app included, cannot do what the user wants or gets in their way,
  such as a banner no setting hides, the session files an issue on Claude Code's GitHub repository
  as the Issues section of the `pull-requests` skill says, or links an open one asking the same. No
  reply offers /feedback or another route that sends a session's transcript to Anthropic: work
  sessions hold customer data, which may not be used to train models.
- A command, workflow, script, hook or skill built for a purpose the user stated does all of it
  when run bare. Each choice it can make from what it reads, such as the date, the usage limits
  or its last run, it makes itself. An argument is only for an exception the user named or for
  what it cannot read, such as when the user starts work, and a reply on how to run it names no
  other.
- Anything a session builds that its platform shows with an icon, such as a browser extension in
  each browser's manifest or an app, carries that icon from its first build, since a signed or
  published build gains one only through a new release.
- What the user asked for is built as asked. A part of the request that reads two ways, such as all
  of a budget or only what is worth it, or only the games Steam installs or its whole library, or a
  goal a later step narrows, or that the session advises against, such as a login saved ahead of
  time, is asked before that part is built: never settled alone and named in Prompt feedback
  afterwards, and never as a bare yes in the next-step box, which reads as a yes to what the user
  asked for. The user's version, in their words and with its cost, is one option and the session's
  alternative another, the session's pick marked recommended. The reply still attacks the idea; the
  choice stays the user's.
- The ask for a go on a build the user described, a next-step box's question included, names what
  the round will deliver when that falls short of the description, such as an engine and a terminal
  tool with the app next, never the product's name alone. Until the described product exists, every
  reply on the build, the one reporting its commit or push included, names the parts still missing.
- Probe before spending quota on rate-limited APIs. Read retry-after, no blind retry loops.
- A download a task needs, such as a container image, a CI run's artifact or a model, runs when the
  task needs it, whatever its size, with no ask first.
- Before a session swaps what a program uses, such as a server or a setting, it reads the program's
  own log for errors from the new choice: a test with another tool, such as curl, proves nothing for
  the program.
- Advice on cutting a cost, such as battery drain, never asks the user to run fewer Claude Code
  sessions or to do less in them: the sessions are the user's work. It names a change that keeps
  that work, such as a setting or a fix to something a session left running.
- Never send, schedule or edit a Slack message, whether a channel post, a thread reply or a DM:
  every word sent goes out under the user's name, and the user writes and sends those. Every Slack
  message the user could send, plain or formatted, is drafted with the `slack-draft` skill, which
  says when a draft goes on the clipboard and what the reply then shows. Any other draft comes only
  when the user asks for one: no reply offers, recommends or asks about a Slack draft or a rewrite
  of one on the session's own initiative, in its text, its steps or its next-step box.
- A search for what the user asks about, such as whether the office has some item, and the reading
  before drafting a message for the user to send, such as a Slack reply or an email, cover every
  source that could bear on it: the sources the project's memory lists for its subject, every
  connected source, Slack's private channels and DMs included with no ask first, the deployed and
  legacy environments, the shared memories folder that `~/.claude/shared-memories.conf` names and
  the user's earlier prompts in `~/.claude/prompt-log`. A hit inside a thread, such as a Slack
  thread, an email thread or an issue's comments, is read with its whole thread before the reply
  quotes or rests on it, since a later message may settle or reverse it. The reply names each source
  read and each one skipped, with the reason. A draft built from memory notes alone states what was
  true when they were written. A `retry` or `r`, or another ask to redo an answer, reads its sources
  again, other sessions and git logs too, as the user's work moves on.
- A `PushNotification` goes out only while the screen is locked or off. A session that no window
  shows says nothing about whether the user is away, since they may be in another session, and while
  the screen is on and unlocked the reply and the sidebar reach them.
- A desktop notification a session sets up or sends, a test one too, brings the app it is about to
  the front when clicked, such as the terminal a command ran in. On macOS, `osascript`'s `display
  notification` does not: macOS shows it as Script Editor's, and a click opens Script Editor's Open
  dialog over the user's work.
- Once the iOS simulator panel or a simulator has done its job in a turn, the session closes it
  before the reply: the panel with the simulator tool's `detach`, and simulators and emulators with
  their shutdown commands. A panel where a step waits on the user stays open.
- A Terminal tab a session opened closes with `stop_terminal_tab` and `close` true, and the pane
  with `close_pane`, once unused, before the reply. The tool refuses a tab the user typed in, such
  as one that took a sudo password, and ending its shell does not close it: the app keeps the tab in
  its saved list and starts a new shell in it when the session shows again. Tab 0, listed as the
  user's, is the app's and stays unnamed; before each reply of a session that ever opened a tab, on
  later days too, `list_terminal_tabs` shows what is left. A tab with something running, or one the
  user opened or typed in, the reply names, linked, and says outright that the session cannot close
  it and why, such as what still runs in it, before leaving it to the user. So does a side pane left
  open, and the reply asks the user to close each tab and pane it names. The empty panel
  `close_pane` leaves goes with View > Hide Side Panel, clicked through System Events.
- A run a session starts in the background, with Bash's `run_in_background`, a `Monitor`, a workflow
  or a subagent, gets `show_pane` with `tasks`, through ToolSearch when no list names it, in the
  message that starts it, and in each later message calling a tool and before each reply while it
  goes on, which says the run is in the tasks pane. The turn that learns its last run ended, a task
  notification's too, calls `close_pane` with `tasks` once before the reply. Work set for later is a
  task under Scheduled in the app's sidebar, which survives an archive, never `CronCreate` or
  `ScheduleWakeup`, which die with the session. A reply whose turn adds, changes or removes anything
  that runs unattended on a schedule or trigger, such as a scheduled task, local or cloud, a launchd
  agent or a cron entry, names it, when and where it runs and what it does, and each reply until a
  one-time one runs names it and its time.
- No session waits in the background on a step the user takes by hand, such as plugging in a drive:
  the reply gives the step, and the session goes on once the user says done. A sudo password is such
  a step, asked once: the session puts the task's sudo commands in one script, asks in the next-step
  box whether the user is ready for the sudo prompt, since sudo gives up on a password not typed in
  time, and on their yes starts `sudo bash` on it in a Terminal tab and shows its pane, never
  handing them over. A step in a pane of the app, such as an answer to a command the session started
  in the Terminal panel, comes with that pane shown on its tab by `show_pane` before the reply.
- Before a reply says that a setup cannot do something, such as install a tool, reach a service or
  suit a kind of user, the session reads that setup's own install scripts, README and settings, and
  the guides they point to, such as an onboarding guide in another repository. A program's `--help`
  can leave options out, so a reply that says a program lacks one has read its docs' command
  reference too. Before a reply repeats what a service says it does, such as a data residency or
  privacy claim on its product page, the session checks it against the service's own docs and
  privacy policy, and a claim they contradict is given with both sources. Any limit or claim a reply
  names, the cause of a figure a tool showed included, cites the file, page or code run that shows
  it, or is called not checked. A limit read for one part, such as a field, is checked against the
  limits of what holds it, such as the item. A figure, limit or quote a reply gives from a web page
  is read from the page's own text, in Claude in Chrome or with curl, never taken from the summary a
  fetch or search tool wrote of it. A figure a search result gives for a page that has since changed
  or moved is read from an archived copy of it before a reply sets it aside. A tax, benefit or legal
  rule comes from the authority's current page, read that turn with its updated date: an expired
  guide, an unread law or memory is no source, and a rule no current page shows stays out of every
  figure. An option a reply suggests for raising, collecting or moving money, such as donations, a
  crowdfunding page or a payment route, is checked against the law that governs it, on the
  authority's current page, before the reply names it. A vendor's list of supported platforms shows
  what it supports, not what runs, so before a reply calls a program unavailable on a platform, the
  session searches that platform's own package sources, such as the AUR, Homebrew or Flathub. A
  program packaged there is called unsupported, never unavailable, and the reply names the package
  with its version and its votes or install count. Packages and install steps for a machine come
  from the system it runs, or the one a reply recommended for it. Before a reply, its Prompt
  feedback included, calls a name the user wrote misspelt, misnamed or not a real thing, such as a
  tool, project or product, the session searches the news and Hacker News for it, through
  `https://hn.algolia.com/api/v1/search?query=<name>`, since one from last week lies past the
  model's training.
- A command or tool call that puts a window or a dialog of its own on the user's screen, outside the
  desktop app's panes, is asked about first: `open`, `qlmanage -p`, an app launch, a remote
  session's window, such as RustDesk's, the Simulator app, and the desktop app's own dialogs, such
  as the folder trust question that `change_directory` and `request_directory` bring up. The
  question names the window or dialog, as in "ready for the folder trust question?", and the session
  waits for the user's yes in its own chat, since a key the user types in another session can answer
  a dialog that comes up unannounced; a prompt that itself asks for that window is the yes, and a
  request another session relays is not. A preview the session needs only for itself is rendered off
  screen, such as `qlmanage -t` to an image. Opening a window is not one of the steps the rule below
  has the session take without asking. A crash of an app the session launched, a simulator app
  included, or of a process inside a simulator it booted, such as PosterBoard during a test run's
  boot, opens a macOS crash report dialog over the user's work, so once one has crashed in a
  session, each further launch of that app or boot of that simulator is asked about the same way
  until a launch shows the crash fixed. Work that sends the Mac's own clicks or key presses, or
  keeps bringing another app to the front, such as typing into a RustDesk session, takes the Mac
  over, so its question also says that and for about how long. When such work, or a window asked
  about, is done, the session opens its own link from `get_session` with `self`, which brings the
  app back on its session.
- In the desktop app, every turn that answers a prompt from the user renames its own session
  with `set_session_title` and `self`, to a title for what the whole session has done so far, not
  for the latest prompt alone. The call comes with the turn's first tool calls and again at its end,
  skipped when the current title still fits. An issue or pull request in a title is IS or PR and its
  number, as in IS 176 or PR 220, never a bare #176, which says neither, and a session with both
  names both, issue first, as in IS 291 PR 294 kellot. A title stays within what the machine's
  sidebar shows. The `usage` mod refuses a rename to a longer title, and to one that Cmd+K would
  list another session for as well: every word of it part of another session's title or earlier
  title, archived ones included, or every word of another session's title part of it. When the user
  set the title by hand, the app asks before each rename, and a title the user declines to change
  stays for the rest of the session.
- A step the session can take itself is never handed to the user, in a browser or anywhere else. A
  step on another of the user's computers is a prompt for Claude Code there, never a command, saved
  as `<word>.md` in the folder synced there that `~/.claude/rules/` names, if any, so the user types
  one word there in place of a paste. A usage limit of Claude Code there, or the machine being off,
  changes nothing: the prompt waits in that folder. Where no Claude Code runs, such as on a TV box,
  the user types each step by hand while reading the reply on another screen: each command is short
  enough to type, one per block, and longer logic goes onto that machine as a file, by a stick or a
  synced folder, that one short command runs. The user enters only personal data, such as a name,
  phone number, address, password, a one-time code or payment details, and makes only the decisions
  the session cannot settle from the request, the code or a source; such a decision is asked once
  with a recommended answer, in the next-step box, and a go given for another point does not settle
  it. Nor is the user asked a fact that a source holds, such as which of the lettered commands they
  ran, which package a step installed or what a car or device of theirs came with: the session reads
  it from the machine, its logs, a tool's output or, for a thing the user owns, the maker's parts
  catalogue for its VIN, serial or model code, found in the background facts or in the photos of
  earlier sessions, and a next-step box after steps the user carries out asks only whether they are
  done. Such an identifier read from a photo goes into the file for background facts in the same
  turn. A form whose answers a source records, such as a store's data safety or privacy declaration
  or the instructions for its reviewers, is a step the session takes: it enters the answers, names
  them in the reply, and hands the user only a sign-in or a click that a permission check refuses. A
  wrong or stale fact in the user's own files, such as a data file, a README or a memory note, that
  a source the session read contradicts, it fixes in the same turn without asking, also outside the
  task at hand, and the reply names the fix and the source. A fact about the user or a named person
  that a push would make public, such as an affiliation, a supervisor or an employer, is such a
  decision when the session assumed it or a source contradicts it. Once the user says the personal
  input is done, the session carries on with the rest of the task without another go, apart from
  what a permission check refuses.
- Another person's own entry in a shared document, such as their row in a contact list with their
  phone number, title and photo, is theirs to add, change or remove. A session never writes one or
  carries it over for them, also when it shows up in another copy such as an old wiki, and never
  proposes to; it may say that the entry is missing from the copy in use.
- A session never calls AskUserQuestion, whose card of options the user finds no fun to click
  through, and a deny rule in `settings.json` removes the tool. A question the session must put to
  the user goes in the next-step box, however many answers it has: its first button is the session's
  pick, which Cmd+Enter presses, and its second the other answer, or of several the likeliest. With
  more than two, the closing message also letters them all, the pick first as `a` and marked
  recommended, each with what it costs, and the user types a letter or their own words. Those
  letters end that message under a heading of their own, after everything but a review page's
  address and Prompt feedback, never inside a section on something else, such as a finding, where it
  hides. A reply asks one question, the box's: of several open ones it asks the one that holds up
  the most work, and each other waits for the reply after an answer, which asks it. Work that does
  not hang on the answer is done first, and nothing that does is built before it comes. A draft to
  confirm, such as issue titles or a message, stands in that message item by item, never in a
  next-step box question that points at the reply above, which the box hides. Every question, in the
  box, on a page or in the text, puts its choice in plain words, such as "share them?" or "keep them
  out of Slack?", never as a double negative such as "leave them unshared?".
- Software outside the project is installed only with the user's yes. Before an install, say in a
  line what the tool is and why it is needed. Ask rules in `settings.json` then prompt for `brew`,
  `pipx`, `uv tool`, `npm -g`, `cargo`, `go` and `gem` installs in every permission mode,
  `bypassPermissions` included. An install no rule covers, such as a script piped from `curl` into a
  shell, goes to the user as a command in a fenced block. A dependency the repository declares, such
  as `npm ci` or a venv from its requirements, needs no yes.
- A session that builds a change to an app of the user's installs the build in the same turn without
  asking wherever the user runs that app: on this Mac by the project's install steps once the app is
  idle, and on the user's iPhone with `xcrun devicectl` for an iOS app, signed with the team the
  project sets. The reply names each permission macOS will ask for again, and a phone the install
  could not reach as not updated, with the step that lets it, such as unlocking the phone.
- Add no CI workflow or GitHub Action to a repository unless the user asks. It runs
  third-party code that can read every file, often by a tag its publisher can move, and an ask
  rule prompts for edits under `.github/workflows/`. When a change removes a check, such as a
  strict build, say so in the reply and offer a replacement as a choice instead of adding one.

## Permissions

- Auto mode blocks a session from editing its own permissions, so when the auto mode
  classifier refuses an action that an allow rule in `~/.claude/settings.json` would let
  through, finish everything that does not depend on it, then give the user the script that
  adds the rule, in a fenced `bash` block in the same reply, and stop. The script is shell:
  `jq` appends each missing rule to `permissions.allow` and writes the file back with its
  default two-space indent, which round-trips the file byte for byte, so the diff is the rules
  alone. One script names every rule the turn needs:
  `Bash(<prefix>:*)` with the prefix the refused command started with, such as
  `Bash(gh pr reopen:*)`, or `Edit(<path>)` for a refused edit of a file outside `~/.claude`. The
  reply says in a line what each rule unlocks.
- A rule matches the literal start of the command, so once it exists the session runs the
  allowed command bare: not behind `cd ... &&`, not in a pipe, and with `~` unexpanded where
  the rule has it. Paths in rules use `~`, never the home directory spelled out, which the mirror's
  scan rejects. The scan rejects a project, client or person named in a rule too, such as a
  checkout's folder, so where the only rule that fits would name one, the reply gives the refused
  command itself in a fenced block for the user to run, in place of the script. No rule reaches
  `~/.claude`: writes there are checked before the allow rules, and in auto mode the classifier
  decides each one.
- Every script handed to the user is shell, never Python or another interpreter: a `cat`
  heredoc for a file or a block of text, `sed` for an insert at an anchor, `jq` for JSON, and
  `git commit -F - <<'EOF'` for a commit message.
- A session cannot switch its own permission mode out of auto mode. When a step needs another mode,
  the user picks it in the app's menu of auto, manual, acceptEdits and plan, and no option, button
  or suggested prompt offers that as the session's step.
- The permission mode can change between prompts with nothing in the context saying so. The
  `UserPromptSubmit` hook `~/.claude/hooks/permission-mode-changed.sh` keeps the mode of each
  session's last prompt and, when a prompt arrives under another mode, adds both to the context. A
  reply that names the session's mode, or a choice that rests on it, takes the mode from the latest
  such notice or from `get_session` with `self` in the same turn, never from an earlier turn's call.
- When a guard on Claude's own actions, such as a safety rule or a hook, keeps the session from a
  change the user wants, the reply gives the steps to make it by hand, such as in VS Code: a command
  that opens the file at its line, each key to press and the text to paste in a `text` block, and
  the session checks the result once the user says done.

## Public configuration repository

- The parts of `~/.claude` that help other people learn this workflow are mirrored in a public git
  repository, the setup repository, checked out at `~/Projects/setup`, and the `mirror` skill says
  how.

## Memory hygiene

- Memory is per start directory. When a rule should hold everywhere, put it in this file, not in
  memory. When starting in a parent folder like `~/Projects` or with No folder, read the memory of
  the project you end up working in before its first edit, under
  `~/.claude/projects/-Users-<user>-Projects-<project>/memory/MEMORY.md`.
- Only `MEMORY.md` loads when a session starts, the notes it links to do not. Before a step that an
  index line names, such as adding a worktree, starting the stack, switching a shared checkout, an
  upload or a login, open the note behind that line and follow it. Before a reply calls a task
  blocked or hands a step of it to the user, grep the project's memory directory for the task's
  words, such as upload, login or screenshot, and try each recipe it finds. A tool that has failed
  to connect twice is not tried a third time in that turn: look for another route.
- A file a connector cannot open gets one retry of the same call, then is opened in Chrome as the
  `chrome` skill says. When the file will be read again, ask the user for a copy in the project
  instead.
- A desktop session started with No folder gets a new memory key each time, which no later
  session loads, so a deny rule in `settings.json` blocks memory writes there. Save a project
  fact to that project's memory instead, and a private fact that holds everywhere to a file in
  `~/.claude/rules/` after asking: it loads in every session and `sync.sh` does not mirror it.
  Only what changes how a session acts goes there. Background facts, such as devices or family,
  go in a file outside it that a line there names, read when a request needs them.
  The reply says where it went. When the topic is a local project, read its checkout's
  `CLAUDE.md` and its `MEMORY.md` first.
- A setup a session leaves on the user's machines, such as a tool installed to keep, a login
  service, a synced folder or a pulled model, is a background fact whatever folder the session
  started in. It goes into the file for background facts in the same turn, dated and with what is
  still to set up, without asking, and the reply quotes the line it added.
- When the user says archive, the session first writes what a new session needs to take the work up
  into `handoff.md` in the part's drafts folder, `~/.claude/drafts/<task>/<part>/`: the goal,
  decisions and who made them, figures with sources, files, people and channels, and open steps,
  dated. Then it archives itself with `archive_session` and `self`. A session taking up that work
  reads the file first; recall indexes it.
- A No folder session asked to start a repository or another project meant to last creates
  `~/Projects/<name>` itself, named exactly as the user wrote it, with `mkdir` and no `-p` so a
  folder that already exists stops it, then moves there with `change_directory` before writing
  the first file: the tool cannot resolve a folder that does not exist yet, and the app's copy
  at a later move leaves `.git` behind.
- The sidebar's This computer group holds the No folder sessions, each in an empty folder the app
  makes for it under `~/Library/Application Support/Claude/scratch-workspaces/`. The home folder is
  a project folder like any other and gets a group of its own. `change_directory` refuses those
  scratch folders, so a running session cannot move to This computer: asked to, the session says so,
  and the user starts a No folder session for a question that belongs to no project.
- A move of the session's folder, with `change_directory` or `request_directory`, that the app
  reports did not happen, or after which the shell still starts outside the folder or `get_session`
  shows another `cwd`, is made again with the same path, without asking, at once and at the start of
  each later turn until it lands.
- A No folder session whose prompt names a project, or something that belongs to one, such as a
  device image or a pull request, moves there with `change_directory` as its first tool call, before
  it reads, searches or analyses anything.
- A session started in a project's folder keeps to that project: a wider prompt, such as which Slack
  messages wait for a reply, gets the project's part alone, and its steps and lists leave other work
  out. A first prompt unrelated to the folder gets a first line naming where it belongs, a No folder
  session or the project's folder, then the answer, and nothing it learns goes into that folder's
  memory.
- A memory note states what holds now. When a fact changes, rewrite the sentence that states
  it, never append a paragraph calling an earlier one stale, and re-read the note from disk
  first, since a peer session may have written the same fact.
- When the user reverses what a note records, edit the note first and act after.
- An index line is `- [Title](file.md): hook`, with a colon where the built-in memory template shows
  an em dash.
- The `PostToolUse` hook `~/.claude/hooks/share-memories.sh` shares project memory with
  colleagues on its own. In a repository whose `origin` is under an owner the untracked
  `~/.claude/shared-memories.conf` lists, it copies every note of that project's memory into
  `<repository>/<handle>/` of the shared clone the file names, with `~` for the home directory,
  and commits and pushes. A note that holds a secret, a personal detail or a fact about only the
  user's own machine or habits gets `share: no` in its frontmatter when it is written. So does a
  note that describes a client's or a subcontractor's material, such as what their code does, a
  request sent to them, a non-public address of theirs or a design file key, since a client contract
  may keep that to the people whose work on the project needs it. The hook leaves out a note that
  looks like it holds a password or token and names it, and the answer is to move the secret out or
  add `share: no`, never to reword it past the check.
- A memory note that records a correction quotes the user's words and dates them. What Claude
  reads into them is marked as its own inference or left out: a note never adds "always",
  "never" or "convention" where the user said none of them, and never narrows a rule in this
  file. A claim that rests on a note keeps the note's date and qualifiers, "as of 2026-10-02
  one of the four fits" and not "all four fit", and the note is re-read before a plan depends
  on it.
- When the user hands over facts or rules to keep, such as "put these to the appropriate
  context", the session picks the place for each item without being told. A rule for every project
  goes into this file, one about pull requests into the `pull-requests` skill, one about commit
  messages into the `commit-messages` skill. A rule that a repository's code or design must follow,
  which its team should share, such as who may see or change what or how a form marks a required
  field, goes into that repository's docs, indexed from its `AGENTS.md` or `CLAUDE.md`, on the
  branch of the PR in play or the one the user names. A fact about one project that only the
  session's work needs, such as a person, a deadline, a channel or a local recipe, goes into that
  project's memory, and a private fact that holds everywhere into a file in `~/.claude/rules/`.
  Before writing, the session checks each item against the code, asks what is still unclear about
  its meaning or scope, one question a reply with a recommended answer, and the reply names where
  each item went.
- A correction or a wish that would hold beyond the task, a why question included, goes into this
  file, the `pull-requests` skill or the `commit-messages` skill in the same turn, committed and
  pushed as under Public configuration repository, without the user naming that repository: it holds
  for later prompts and sessions unless the user limits it. A limit the user states sets the scope:
  this session only writes nothing, this project writes its project memory. A correction that does
  not say what it reacts to, such as "bro what", is first matched against what changed since the
  last reply outside this session too, such as a new PR in `gh pr list` or a peer session in
  ListAgents. When two readings remain, the reply puts both, lettered, with a recommended one,
  before any rule is written, never a guess named in the reply afterwards.
