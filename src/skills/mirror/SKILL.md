---
name: mirror
description: How the public mirror of ~/.claude in ~/Projects/setup works: sync.sh, commits and mirrors. Load at a prompt that says mirror or dotclaude, before changing CLAUDE.md, settings.json, a rule file, on-demand file, hook, skill, mod, workflow, command or agent under ~/.claude or anything in ~/Projects/setup, and on a new machine.
---

# Public configuration repository

These procedures sit beside the Public configuration repository rules in `~/.claude/CLAUDE.md`.

## Steps with a file of their own

Read the file beside this one before its step, unless this session read it since its last
compaction:

- `hooks.md`, Hooks that back rules: before changing a hook, its entry in `settings.json` or a rule
  that a hook backs, before a mod starts a script on a timer, and for how an edit reaches a session
  that is already running.
- `usage-mod.md`, The usage mod: before changing the `usage` mod or its scripts, or explaining its
  status line, session titles or model switch.
- `sync.md`, how a `sync.sh` run pulls, reconciles and scans: when a run stops, reports a hit or
  leaves a file out, and before changing `sync.sh` or a file that `sync-private.txt` names.

A new rule for one of these goes into its file, which keeps this one under 19,000 characters, below
the 20,000 a compaction gives back whole.

## Writing a rule

- A change to `~/.claude/CLAUDE.md` or to a mirrored skill is made only on the user's go: a prompt
  that says go or push, a correction or wish meant to hold beyond the task as the last bullet of
  Memory hygiene in `~/.claude/CLAUDE.md` describes, or a script from this session that the user
  says they ran. Then it commits and pushes the change with `sync.sh --commit` in the same turn, as
  for any mirrored file. In auto mode the classifier lets most edits of `~/.claude/CLAUDE.md`
  through, so make them, and the mirror's commit and push, in the turn they belong to. Only an edit
  it refuses in that turn, usually text that widens permissions, goes to the user as a `sed` insert
  at a named anchor, with the refusal's reason.

- A `mirror` ask is how the user asks for a rule change, alone or inside a prompt about other work,
  and so is one that names the setup repository or says dotclaude, its name until 2026-11-13. The
  feedback on the prompt never calls it unclear or a second job, and a rewritten prompt keeps it.
- A rule in a mirrored file states what holds now. The incident behind it, its date and the wording
  it replaced go into the commit message, never into the file, and a changed rule is rewritten in
  place rather than followed by a note on what it used to say.
- A rule written from a correction reaches as far as the reason in the user's words, never only as
  far as the form of their example, and adds no condition they did not give: a wish to paste a page
  into Firefox covers every file Firefox shows, not HTML alone, and a wish to type less covers the
  fewest letters that work, not a whole word. What the session already knows about that reach, such
  as a search that matches any part of a name, goes into the rule and into the work redone under it.
  A question on the rule's scope offers that full reach as one option, never only narrower ones.
- The reply quotes the rule as written, names any rule it changed, and is redone under it: a fix
  that a why question shows is missing is made in the same turn, not only named. When the correction
  asks for what the current text already does another way, say in a line how it already does it and
  rewrite the text so it says so plainly. Nothing the correction did not ask for that reaches the
  user outside the reply and the sidebar, such as a phone push or a mail as a fallback, goes into a
  rule only once the user picks it from a question with a recommended answer; naming it in the reply
  afterwards is no ask.
- A session that adds or changes a rule in `~/.claude/CLAUDE.md` finds the memory notes that state
  the old behaviour, by what the rule governs rather than the words of the incident behind it, and
  rewrites or deletes them in the same turn. After each edit of that file the `PostToolUse` hook
  `~/.claude/hooks/claude-md-memory-index.sh` lists every project's memory index lines.

## The checkout

- The checkout at `~/Projects/setup` keeps under `src/` the mirrored files, each named in the
  `mirrored` list of `src/sync.sh`, and its own `docs/`, tests, `sync.sh`, `reflow.sh` and the
  git-ignored lists beside it, and at its root only `README.md`, the licences and `.github/`, as the
  rule on a repository's root in the `pull-requests` skill says. A plain `sync.sh` run fails on
  anything else at the root, and a path given to `--commit` may leave out `src/`. Each copy that
  `sync-mirrors.txt` lists gets what `src/` holds at its own top, with the README's links to
  `src/` shortened to match.
- The mirrored copy keeps the name `CLAUDE.md`. A session that reads files inside the checkout
  would load `src/CLAUDE.md` as project memory on top of the global file, so `settings.json` lists
  `**/setup/src/CLAUDE.md` in `claudeMdExcludes`. Claude Code reads no other mirrored file from a
  repository, so nothing else needs a different name.
- Every file under `~/.claude` that makes up the setup is published, those that hold for the user
  alone included, such as their glossary, the skill for one of their machines or the rules on how
  they want answers: each hook, skill, on-demand rule, rule file, command, agent, list a published
  script reads and helper script that a published file runs or names. Each is in the list in
  `sync.sh` with an entry in the checkout's `docs/what-you-get.md`: a new one in the turn it is
  made, and one moved or split out of a private file too. A setup that lives outside `~/.claude`,
  such as a shortcut on the user's phone or a service on one of their machines, is described in the
  checkout's `docs/`, with its source files where they can be published. Only what would be
  insecure or would expose something private stays out: a secret, key, token, certificate identity
  or device ID, the lists of the scan and the mirrors, the user's name and pronouns, their family,
  health, money, addresses, accounts and orders, another person's name, and their employer, clients
  and work. Such a detail goes into a private file that the published one names by path, such as
  one under `~/.claude/about-me/`, `~/.claude/machine-setups.md`, or a private file in
  `~/.claude/rules/` for what every session needs. A file whose subject is such a detail, such as a
  rule about the employer's tools, stays private whole. A file published from a private one keeps
  the user's quoted words and their dates, less any private detail in them, and a later correction
  added to it takes the same form. The `README.md` stays one screen long: it says what the
  repository is, shows its parts and links the docs.

## sync.sh

- `CLAUDE.md`, `README.md`, the files under `docs/` and the pull-requests skill wrap prose at 100
  columns, a list item's later lines indented under its text, and a plain `sync.sh` run stops on a
  longer line. After an edit of one of them, run `~/Projects/setup/src/reflow.sh` bare in place of a
  reflow written for the edit, as a command of its own rather than chained with `sync.sh`, so the
  hook that watches `CLAUDE.md` counts the change as the session's own edit. It fills greedily each
  paragraph that differs from the checkout's last commit, in `~/.claude` and in the checkout, from
  the line before the first change, and leaves the other paragraphs as they are.
- `sync.sh` holds `CLAUDE.md` and the files of `~/.claude/rules/`, which load into every session
  too, together to the byte count in the checkout's `claude-md-budget.txt`: over it, a run lists the
  sections of `CLAUDE.md` and those files by size, and `--commit` refuses `CLAUDE.md` and each file
  of `rules/`. The session then makes room itself, in the same turn and without asking: it moves a
  block at least as large as the overage, unchanged, into the skill whose description loads it
  wherever the block applies, or into a file of `~/.claude/on-demand/` whose triggers fire there
  when the block matters only around one tool, command, kind of prompt or kind of session, or cuts
  sentences such a skill or file already states, and the reply names each block moved or cut and
  where it went. No sentence that stood in those files before the session's edit is reworded shorter
  or dropped to fit the budget, in the bullet that edit changes too, unless such a skill or file
  states it. Raising the budget is the user's call alone, so a session that finds nothing to move or
  cut takes its own edit back out before it asks, and no uncommitted hunk waits on the answer. After
  a move, a cut or any other change that shrinks them, write their new total rounded up to the next
  1,000 into `claude-md-budget.txt` and commit that file with the rest, so the budget falls with
  every cut and rises only on the user's yes.
- `sync.sh --commit <file> <path>...` commits the named paths and pushes them to the default branch,
  then every mirror below. It refuses a run that names no path, or no path with a change, and before
  anything else a message without the prompts heading the `commit-messages` skill gives. No PR: the
  repository has one owner, though several sessions work in the checkout at once, and every
  `sync.sh` run copies their edits into it too. So name only the files this session's own edits
  touched, never what a `git status` taken around them shows. `~/.claude/hooks/own-hunks.sh` records
  each edit a session makes to a published file, less the edits other sessions recorded while the
  call ran, such as a peer's edit during a test run, and `--commit` takes only this session's edits
  of a named file and leaves another session's in the work tree, so a file both changed needs no
  wait. A Bash call's change counts as the session's when the command, or the text of a script in
  it, names the file. It stops when an edit changes lines another session wrote and has not
  committed, and when the version it would commit holds an edit another session recorded and has not
  committed, and either waits for that commit. A named file with no recorded edit, such as one
  changed by a script the user ran, goes in whole, unless it changed since a call of another session
  began, in the last 15 minutes and not yet ended, which waits for that call: read `git -C
  ~/Projects/setup diff -- <path>` first, and leave out a file with a hunk this session did not
  write and tell that session with SendMessage. When the edit a stop shows is this session's own
  after all, deleting that session's line for it in `.git/own-hunks/<session>` lets it through, and
  a call a hook refused leaves a file in `.git/own-hunks/pending` that can go the same way. A scan
  hit in a file the run does not name only keeps that file out of the mirror copy. A mirrored JSON
  file changed locally goes back into the checkout's key order first, so `claude plugin` and the
  `/plugin` dialog may change `settings.json`. The run stands bare, with no pipe after it, since the
  allow rule for `sync.sh` matches nothing else. An edit or `git restore` of a published file runs
  in a command of its own, never chained with `sync.sh`, since own-hunks records nothing for a
  command that runs it, so `--commit` would put back an edit that such a command undid.
- A file that `sync.sh` lists as left uncommitted and another session edited is committed by the
  session that sees it, as the one exception to leaving such an edit out, once it last changed more
  than a day ago, no session's record in `.git/own-hunks/` names it and nothing in its diff waits
  for the user's go. It goes in a commit of its own, whose message names the session that wrote it
  and quotes that session's prompt, which `~/.claude/hooks/prompt-log.sh print --commit` prints with
  `PROMPT_LOG_SESSION` set to its ID.
- `sync.sh` also copies every published file into each directory listed in `sync-mirrors.txt`, an
  optional file beside it that git ignores, removes there what the checkout has deleted, and prints
  each directory it copied into. With `--commit` it then commits and pushes in each of them with the
  same message and a line naming the checkout commit, so one message is trimmed and redacted for
  every copy. Which directories those are and what each is for lives in the project memory of
  `~/Projects/setup`, never in this skill, in `CLAUDE.md` or in another tracked file, so the public
  repository shows the mechanism and nothing it points at.

## After a push

- Every push to the checkout is followed in the same turn by a pass over the user's open PRs, listed
  with `gh search prs --author @me --state open`. Each PR whose body carries a block the
  `pull-requests` skill puts there, the configuration link or the prompts block, and whose link is
  missing or pins a commit older than a change to a file a PR body follows, gets the link pinned to
  the commit just pushed and the rest of the body brought into line with the rules as they now
  stand, as far as the skill lets an edit of the body change it. Those files are `CLAUDE.md` and the
  `pull-requests` and `commit-messages` skills: `git -C <checkout or copy> diff --quiet <pinned
  hash> HEAD -- CLAUDE.md skills/pull-requests skills/commit-messages` exits 0 for a link that
  stays, since the rules it names are the ones that now stand, so a push that changed only other
  files, such as a workflow, edits no PR. The link pinned is the one to the repository of the
  checkout's `origin` remote, or to that of a copy `sync-mirrors.txt` lists, matched by owner and
  name and pinned to the commit the run pushed there, and it points at the copy the `pull-requests`
  skill picks for the PR's repository, so a link in a PR whose repository's owner also owns a copy's
  repository moves to that copy. A link to another owner's copy of the repository stays as it is,
  hash included. A PR with neither block was written by hand and stays as it is. Nothing is rebuilt
  from another session's context: what the new rules need beyond the body, such as prompts, a verify
  run or new screenshots, is named in the reply under its PR, next to what the edit changed.
  `sync.sh --commit` ends by pinning those links itself: in each open PR it points every
  `<repository URL>/tree/<full hash>` link to the repository or a copy's repository at the commit it
  just pushed there, unless that test exits 0 for it, prints `sync: re-pinned` with the PR's address
  for each body it wrote, and lists the PRs whose link the test still sends to the pass. The pass
  pins by hand only a link on that list or one to the wrong copy, and builds no loop of its own for
  the rest. Each `gh pr edit` of the pass prints the PR's address, and the app binds the session to
  the last one it printed, which puts that PR on the session's sidebar row. So the pass ends with
  `get_status` from the `ccd_pr` tools, and a PR it names that the session does not work on is
  unbound with `unbind_pr` before the reply.
- When the user asked why a problem still shows in a teammate's work or setup, such as issues a
  teammate's merge left open, the reply that reports the push also gives a prompt the user can hand
  to that teammate, who runs a copy of this setup, and other pushes give none. It stands in a `text`
  block of its own, so the teammate fetches nothing. It carries the change itself: each new or
  rewritten rule as it now reads, or a new or changed script whole, with the file and the section or
  neighbouring rule it goes beside, since their copy may be older and its lines differ. It tells the
  teammate's Claude Code to put each one in place in their own copy under `~/.claude`, to keep their
  local changes, and then, if they keep a mirror of their own, to commit and push it as their
  `mirror` skill says, and it says go, which their copy of these rules waits for. It names no
  project, client or person, so it can be passed on as it is.

## Identity and contents

- Commits there carry the identity configured in the checkout, and the rule in `~/.claude/CLAUDE.md`
  about never overriding the git author applies to it as it stands: the user's own name with a
  disposable address.
- That repository never contains another person's name, an employer, client or customer name, the
  name of a work project or of a private group the user belongs to, a secret, or anything else that
  discloses what the user works on. A public project of the user's own, such as an open-source
  repository under the same account, may be named. The user's own
  name may stand in the history, as the author or in a quoted prompt, but in no published file,
  which the scan enforces. No email address either: the disposable address lives in the checkout's
  git config and nowhere else. Redact quoted prompts with square brackets where needed, as for
  upstream PRs, and quote only the part of a prompt that is about the configuration, as the
  `commit-messages` skill says; the mirrors follow the same rule. An example in a
  published file is a generic English placeholder, never a label, address, number or tool name from
  the session's project or employer, and a term that slips through goes into `sync-deny.txt`.

## New machine

- Follow the checkout's `docs/install.md`, taking everything (option b), then its identity step
  before the first commit, with the name and address `git log -1 --format='%an <%ae>'` prints for
  the existing history.
