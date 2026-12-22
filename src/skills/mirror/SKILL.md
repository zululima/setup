---
name: mirror
description: How the public mirror of ~/.claude in ~/Projects/setup works: sync.sh, commits and mirrors. Load at a prompt that says mirror or dotclaude, before changing CLAUDE.md, settings.json, a rule file, on-demand file, hook, skill, mod, workflow, command or agent under ~/.claude or anything in ~/Projects/setup, and on a new machine.
---

# Public configuration repository

These procedures sit beside the Public configuration repository rules in `~/.claude/CLAUDE.md`.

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
- An edit made to `~/.claude/CLAUDE.md`, to `~/.claude/skills/pull-requests/SKILL.md`, to the
  `commit-messages` skill or to the `models` skill from another session reaches a running one
  through `~/.claude/hooks/claude-md-changed.sh`: once one differs from the copy the session last
  saw, the hook adds the diff to the next prompt. For the first three that stands in for a re-read
  before a commit message or a PR body, and the hook also adds the diff to the next `gh pr` create,
  edit or merge, and for `~/.claude/CLAUDE.md` and the `commit-messages` skill to the next commit or
  `sync.sh --commit`. It blocks that command once with the diff, unless every change lies in a
  section of `~/.claude/CLAUDE.md` whose rules shape no commit message or PR body, such as Running
  things, or in the `pull-requests` skill and the command merges no PR: its diff then comes as
  context with the result, and a PR body that misses a new rule gets another edit. A change to the
  `models` skill holds no command: it comes with the next prompt alone.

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

- `sync.sh` pulls the checkout fast-forward, then reconciles each mirrored file: one the pull
  changed is installed into `~/.claude`, one changed locally is copied into the checkout, and one
  changed on both sides stops the run for a manual merge. One missing from `~/.claude` is installed
  too, unless `.git/sync-local-files` shows it was there at the last run and neither the pull nor an
  uncommitted checkout copy changed it: the file sync deletes a file on both machines before the
  commit that deletes it reaches the other checkout, and the run names the first five it leaves
  out and counts the rest. It then scans everything that would be published for the local user
  name, home paths, the git identity, email addresses and credential-shaped strings, exits non-zero
  on a hit, and prints `git status`. Literals listed one per line in `sync-allow.txt`, when that
  file exists, are exempt. Literals listed one per line in
  the git-ignored `sync-deny.txt` fail the scan in any case, and `sync.sh --check-message`, run from
  the untracked commit-msg hook of the checkout and of each mirror, holds commit messages to the
  same list, less the literals that `sync-deny-skip.txt` in that repository's git directory lists,
  such as an employer's name in a repository the employer owns.
- A file sync that shares `~/.claude` between two computers brings a mirrored file over from the
  one that committed it before the pull here, a run copies it into the checkout, and git then
  refuses the pull over that copy. `sync.sh` gets past that by itself: when every file in the
  pull's way is a mirrored file whose checkout copy holds the same bytes as its `~/.claude` copy,
  it puts those copies back to HEAD, fast-forwards and reconciles. A checkout copy that differs
  from a `~/.claude` copy changed since HEAD, such as one an earlier run copied in before the file
  sync brought a newer file, first gets the `~/.claude` copy, as the reconcile would give it
  anyway, so the pull runs in that same run. A file whose `~/.claude` copy is the pulled version
  ends clean, and one that holds more, such as another session's uncommitted hunk, gets that back
  as a local change: a copy that removes no line the pull wrote and adds back none it removed holds
  the pulled change, and is never called changed on both sides. A copy that lacks the pulled change
  still stops the run, as does a pull refused for any other reason, such as a change to a file that
  is not mirrored, a change made only in the checkout copy or a commit made here that the remote
  lacks. No `~/.claude` copy is overwritten on the way.
- `hooks/mirror-sync.sh` runs a plain `sync.sh` in the background at the start of every prompt of
  every session, so the pull and the reconcile need no run of their own. It commits and pushes
  nothing: local changes wait in the checkout for the session that made them. What stops a run, such
  as a pull that would overwrite a change to a file that is not mirrored, reaches each session once
  as context at its next prompt, and the reply names it. Runs take `.git/sync.lock`, and one waits
  for another.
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
- `sync.sh` also copies every published file into each directory listed in `sync-mirrors.txt`, an
  optional file beside it that git ignores, removes there what the checkout has deleted, and prints
  each directory it copied into. With `--commit` it then commits and pushes in each of them with the
  same message and a line naming the checkout commit, so one message is trimmed and redacted for
  every copy. Which directories those are and what each is for lives in the project memory of
  `~/Projects/setup`, never in this skill, in `CLAUDE.md` or in another tracked file, so the public
  repository shows the mechanism and nothing it points at.
- A file under `~/.claude` that names a project, client or person can still reach the mirrors:
  `sync-private.txt`, beside `sync.sh` and ignored by git, lists such files one per line, and
  `sync.sh` copies each from `~/.claude` into every mirror, never into the checkout, scanning it
  for credentials alone. Named after `--commit`, they are committed in the mirrors only, and a run
  that names no other changed path commits nothing in the checkout. The mirrors' commit-msg hook
  still checks the deny list, so the message names such a file by what it does. A file that no
  copy may hold, such as one with a contract's figures, stays off the list. Which files the list
  names lives in the checkout's project memory, and each of them ends by saying it is mirrored.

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

## The usage mod

- The `usage` mod in `~/.claude/mods/session-usage`, which `CLAUDE_CODE_PLUGIN_DIRS` in
  `settings.json` loads in every session and `CLAUDE_CODE_PLUGIN_DIR_WATCH` reloads on every edit,
  keeps a status line under the prompt: a circle and how much of the plan's weekly limit is used,
  before it a keycap five emoji with the same for the 5-hour limit on a plan that has one, and
  after it an open book emoji with the same for the weekly limit of Fable on a plan whose usage
  card shows one, each until it resets. The circle is blue, yellow from 75% and red from 90%, where
  the app's usage bars turn those two colours, and Fable's shows only once it is yellow or red, the
  book standing alone before that. Before them stand a cookie emoji and the minutes left
  of a sign-in in the session's Chrome tabs while one lasts. The limits come from what a turn's
  responses report and from the app's usage card, which one session of the machine asks once a
  minute and which alone gives the Fable limit, and every session keeps them in
  `~/.claude/plan-limits.json` beside what `hooks/plan-limits.sh` writes from a terminal's status
  line, a window giving way only to the same window further along or to a later one, or to a usage
  card figure over 10 points under it, which an early reset gives. That script leaves the Fable
  limit on file as it finds it and prints it after its own two. It shows the tasks pane each time
  a window starts to show the session, from Claude's `show_pane` with `tasks` to its `close_pane`,
  reading the app's layout every 5 seconds meanwhile, and closes it on the first such read that
  finds a window showing the session after a `close_pane` that none showed. It also starts the title
  of each open session in the app with the machine's emoji from `MACHINES` in `hooks/register.ts`,
  a penguin on Linux and a red apple on macOS, since Remote Control lists the sessions of both
  machines together, then a fire emoji and the minutes its prompt cache stays warm, renamed as they
  count down, an alarm clock in the last minute or an ice cube once it is cold, or
  with a gear emoji while the session's last turn ended with background work in flight, which the
  `Stop` hook's input lists, or between its turns while a job it added to a queue outside the session
  waits or runs, which the queue marks in `usage-queued` with the session's id and the path of the
  job's file, and never for a session it started, after a rename too, unless the user set the title
  by hand. It refuses a rename to a title longer than the sidebar shows less 4 for the
  minutes and 3 for the machine's emoji, `floor((width - 112) / 7) - 7` characters, `- 4` on a
  system that `MACHINES` gives no emoji, and never under 16, from `bootFrameLayout.sidebarWidth` in
  the app's `config.json`, which the user drags per machine, and
  ends the descriptions of `set_session_title`, `start_session` and `hand_off_to_session` with that
  number, read again after each compaction.
- The mod switches a session's model and effort once the turn it is in ends, so that turn finishes
  on the model it started on. `/switch opus xhigh`, typed in any session even while it works, or
  Claude's `switch_model` tool, `mcp__usage__switch_model`, writes the request to
  `~/.claude/model-switch/<transcript id>.json`. That session's own mod applies it when its turn
  ends, before its next turn's first request, or within 10 seconds while it is idle, through the
  app's `set_session_model` and `set_session_effort` with `self` in the desktop app, which keeps
  the app's model menu right, and through `/model` and `/effort` elsewhere. An alias the app
  refuses goes to the newest id its refusal names that holds the alias. The file sync carries the
  request to the other machine, so a session there is switched by its transcript id, the name of
  its `.jsonl` under `~/.claude/projects`, and what the app answered lands in
  `~/.claude/model-switch/done/`. A switch wakes no session: the new model writes the context
  again at the next prompt.
- The mod also has every open session follow the `ultracode` key of `~/.claude/settings.json`, which
  Claude Code itself reads only as a session starts. Within 10 seconds of a change while the session
  is idle, or once its turn ends, the mod runs `/effort ultracode` or `/effort ultracode off` in it
  and keeps the value it followed, with the answer, in `~/.claude/model-switch/ultracode/<transcript
  id>`. So `/effort ultracode off` typed in one session holds there until the key changes again.
- The desktop app cuts the line at about 40 characters, so it stays within that, and no hook adds
  it to the transcript as a notice.
- The mod and its scripts run on macOS and on Linux alike. The app keeps its session records in
  `~/Library/Application Support/Claude` on macOS and in `~/.config/Claude` on Linux, and every
  path to them tries both. Every shell call works with the BSD and the GNU tools: GNU `stat -c`
  before BSD `stat -f`, `date -d @<seconds>` after `date -r`, `pgrep` without `-q`, and Chrome
  matched as `Google Chrome`, `chrome` or `chromium`. A change to the mod is run on this machine
  against the live sessions before it is committed, not only through `claude plugin test`, whose
  mocks never run the scripts.

## Hooks that back rules

- A hook that `settings.json` registers runs in every session of the machine while it is edited,
  so a change of more than one edit to it is made in a copy in the drafts folder, tested there and
  put in place with one `mv`. A hook that reads prompts is tested on a task notification, a peer
  session's message and a session's opening prompt from another session too, and acts on none of
  them unless they are what it is for.
- A `UserPromptSubmit` hook in `~/.claude/settings.json` runs `~/.claude/hooks/git-fetch-prune.sh`
  in the background on every prompt. Inside a repository with remotes it fetches all of them with
  pruning at most once every 15 minutes per repository, with every credential prompt disabled so
  it can never hang a prompt. It is a safety net, not a substitute for fetching before a decision.
  A `PreToolUse` hook, `~/.claude/hooks/git-fetch-before-remote-base.sh`, is that fetch for a
  command that branches, rebases, merges, hard-resets or adds a worktree from an `origin/` or
  `upstream/` ref: it runs the same script and waits, unless a fetch ran in the last 2 minutes.
- A `Stop` hook, `~/.claude/hooks/stop-unreachable-claim.sh`, sends a turn back once when its
  closing message says in the first person that something could not be opened, read, reached, found
  or uploaded, and no Claude in Chrome tool ran since the prompt. Its phrase list is a heuristic
  that backs the rule in the `chrome` skill that tries Claude in Chrome before calling a page out of
  reach.
- A `Stop` hook, `~/.claude/hooks/stop-gendered-pronoun.sh`, sends a turn back once when its closing
  message, or the recap or question of its next-step box, calls someone he, him, his, she or her
  outside code, quotes and links, unless the reply names a person whom `~/.claude/rules/pronouns.md`
  lists with those pronouns and their source. It backs the rule, in Claude Code's system prompt and
  in that file, that a person whose pronouns no source states is they.
- A `Stop` hook, `~/.claude/hooks/stop-prose-lint.sh`, sends a turn back once when its closing
  message, or the recap or question of its next-step box, names a company with its form Oy or Oyj
  outside a table, a text block and a line with a business ID, writes a dash or bullet character,
  a typographic quote, an arrow or an ellipsis character, opens with a Finnish yes word, or points
  to an earlier reply or to text above, outside code, quotes and links, and when a turn with no
  `wrap_up` call ends on a question over 100 characters, or on one that asks to merge a pull request
  with no sentence on the app's merge button. It backs the Prose rules of `~/.claude/CLAUDE.md` that
  a pattern can check, and the merge question's bullet of `~/.claude/on-demand/next-step-box.md`.
- Two hooks back the two stack rules in `~/.claude/on-demand/local-stacks.md` and replace
  neither. A `Stop` hook, `~/.claude/hooks/stop-running-stack.sh`, sends a turn back once when it
  started a stack that is still up. A `PreToolUse` hook, `~/.claude/hooks/stack-held-by-peer.sh`,
  refuses another session's start, restart, stop or removal of a stack that an active session
  started.
- A `PreToolUse` hook, `~/.claude/hooks/cd-fall-through.sh`, refuses a Bash command with a part
  after a `cd` that runs when the `cd` failed, unless the `cd` goes into a directory that exists
  already. It backs the rule in `~/.claude/CLAUDE.md` on commands that run in another directory.
- A `PreToolUse` hook, `~/.claude/hooks/cd-into-synced-folder.sh`, refuses on Linux a `cd` or
  `pushd` outside a subshell that moves the shell away from the session's start directory, unless
  it goes back there or stays where the shell is. The Bash tool keeps that directory for the calls
  after it, and the Linux sandbox leaves empty placeholders such as `.claude/.cc-writes` there. Its
  refusal says so, and for a folder that Syncthing's `config.xml` shares, or `~/.claude` and
  `~/Misc` when it names none, that Syncthing carries them to the other machine. It backs the rule
  in `~/.claude/CLAUDE.md` on commands that run in another directory.
- A `PreToolUse` hook, `~/.claude/hooks/no-identity-override.sh`, refuses `-c user.name=` and `-c
  user.email=`, the `GIT_AUTHOR_*` and `GIT_COMMITTER_*` name and email variables and `git commit
  --author`, and asks the user before `git config` sets or unsets a name or address. It backs the
  rule in `~/.claude/CLAUDE.md` that never overrides the git author.
- A `PostToolUse` hook, `~/.claude/hooks/detach-started-session.sh`, hands the `detach_session`
  step back to the model after each `start_session` and `hand_off_to_session` call, and the
  `archive_session` step of a spawner, a session with nothing left after the hand-over. It backs the
  rules in the `models` skill that no session nests under another and that a spawner archives
  itself. A `Stop` hook, `~/.claude/hooks/archive-when-done.sh`, backs the same rule for a spawner
  that ended its turn without archiving, and the rule in `~/.claude/CLAUDE.md` that a session with
  nothing left asks in its next-step box whether to archive it. It also checks a turn that another
  `Stop` hook sent back, and sends it back once more only until its own feedback stands in the turn.
- A `PreToolUse` hook, `~/.claude/hooks/no-session-cards.sh`, refuses a `start_session` card, an
  "own_initiative" proposal or an "offer", and names the next-step box question in its place. It
  backs the rule in the `models` skill on offering a session.
- A `PostToolUse` hook, `~/.claude/hooks/git-submodule-update-after-switch.sh`, runs the update
  after every Bash command that switches and adds `git submodule status`, or the error that
  stopped the update, to the context. A switch given to the user still carries the update.
- While the screen is on and unlocked and, on Linux, no fresh away file says the user has left, the
  listeners in `~/.claude/presence` keep the file that `CLAUDE_CLIENT_PRESENCE_FILE` names there,
  and a `PreToolUse` hook,
  `~/.claude/hooks/push-only-when-locked.sh`, refuses a push while it is. They back the
  `PushNotification` rule in `~/.claude/on-demand/notifications.md`.
- A `PreToolUse` hook, `~/.claude/hooks/no-git-checkout.sh`, refuses `git checkout`. It backs the
  rule in `~/.claude/CLAUDE.md` on `git switch` and `git restore`.
- A `PreToolUse` hook, `~/.claude/hooks/commit-message-width.sh`, refuses a commit whose message,
  read from `git commit -F` or `--file`, a heredoc after `-F -` or `sync.sh --commit`, has a line
  over 72 columns with a space to break at. It backs the rule in the `commit-messages` skill on
  wrapping at 72 columns.
- A `PreToolUse` hook, `~/.claude/hooks/commit-signoff.sh`, refuses a git commit with no `-s`,
  `--signoff` or `Signed-off-by` line with the git config address in a repository that has
  `.github/dco.yml` or whose contributing guide or workflows name a DCO, the Developer Certificate
  of Origin, `Signed-off-by` or `--signoff`, and anywhere else a commit that carries one of the
  three. It backs the sign-off rule in the `commit-messages` skill.
- A `PreToolUse` hook, `~/.claude/hooks/project-memory.sh`, gives a session the `MEMORY.md` of a
  project under `~/Projects` other than the one it started in, at its first call that names a path
  there or runs inside one: a read or a command gets it as context, and the first edit is refused
  once with it as the reason. An edit of a file under `~/.claude` that `sync.sh` mirrors counts as
  the setup project. It comes once per session and project, and again after a compaction or a clear
  unless the transcript read it since. It backs the first rule of Memory hygiene in
  `~/.claude/CLAUDE.md`.
- A `PreToolUse` hook, `~/.claude/hooks/drafts-folder-reuse.sh`, refuses nothing: when a command or
  a write names a folder under `~/.claude/drafts` or `~/Downloads` that does not exist yet, it adds
  up to six folders of `~/Downloads`, `~/Archive`, `~/.claude/drafts`, `~/.claude/pages` and
  `~/.claude/archive` whose names share a word of four or more letters with it, once per session and
  name, leaving out a word that more than ten folder names hold. It backs the rule in Running things
  of `~/.claude/CLAUDE.md` that a later session of the same work adds to the folders it left.
- A `PreToolUse` hook, `~/.claude/hooks/zsh-colon-modifier.sh`, refuses a command that writes an
  unbraced variable before a colon and a letter that zsh reads as a modifier, such as `$ref:src`,
  outside single quotes and heredoc bodies, where the Bash tool runs zsh, and shows the braced form
  `${ref}:src`. It takes the place of a clause in the zsh rule of Running things in
  `~/.claude/CLAUDE.md`.
- A `PreToolUse` hook, `~/.claude/hooks/root-rendered-only.sh`, refuses once a `git push` that adds
  an entry at the root of a public repository of the gh user's own, not a fork and with no GitHub
  Pages site, other than one GitHub renders or reads there, against the remote's default branch as
  last fetched. It backs the rule on a repository's root in the `pull-requests` skill.
- A `PreToolUse` hook, `~/.claude/hooks/dream-sim-gate.sh`, runs `src/test/dream-sim/checks.mjs` of
  the checkout on a `dream.js` that a Workflow call starts by its path and refuses the run while a
  check fails, and `sync.sh --commit` refuses a commit naming `workflows/dream.js` or a file of
  `test/dream-sim/` while a check fails on `~/.claude/workflows/dream.js`. A run started by the name
  dream, as the timers start it, passes unchecked. Both back the rule in Running things of
  `~/.claude/CLAUDE.md` to run the verify command after meaningful edits.
- The `PreToolUse` hook `~/.claude/hooks/no-github-posts.sh` refuses a GitHub post that no prompt
  asked for and gave every word of, apart from an approval with no comment. It backs the rule in
  `~/.claude/CLAUDE.md` that never posts on GitHub.
- The `Stop` hook `~/.claude/hooks/prompt-feedback-box.sh` sends a turn back once when a typed
  prompt opened it and none of the last three paragraphs of its last message, code blocks left out,
  speaks of the prompt or gives it rewritten, in English or Finnish, or when they say the fault
  was Claude's and then that the prompt did not say something or that saying it would have saved
  a step, or that a part of the prompt reads two ways and the turn built both readings, and marks
  a prompt that repeats a button's words, or of at most five words in any case after a reply that
  closed with a question. It backs the Prompt feedback rules of `~/.claude/CLAUDE.md` and its rule
  in Running things that a part of a request that reads two ways is asked before it is built.
- The `Stop` hook `usage-waiting.sh` sends back once a turn that ends with none in flight while the
  pane stays shown. It backs the rule in Running things of `~/.claude/CLAUDE.md` on the tasks pane.
- The `PostToolUse` hook `~/.claude/hooks/memory-plain-characters.sh` hands back every em dash in a
  memory file changed in the last two minutes. It backs the rule in Memory hygiene of
  `~/.claude/CLAUDE.md` on index lines.
- The `UserPromptSubmit` hook `~/.claude/hooks/safeguard-flag-suggest.sh` holds, once a session,
  the first typed prompt on Opus 5.5 or Fable 5.2 that holds a word from its list, such as exploit
  or injection, with a notice that suggests Sonnet 5.5 or a rewording. It also holds the first
  prompt sent to a session whose last reply a safeguards flag stopped, with a notice that suggests
  Sonnet 5.5 for a cyber or cryptanalysis flag and a new session for another category. Either way
  the next prompt goes through. It backs the rules on safeguard flags in the `models` skill.
- The `PermissionDenied` and `PostToolBatch` hook `~/.claude/hooks/run-allowed-bare.sh` notes a
  refused Bash command that starts with an allowed prefix and goes on only with trimming, such as
  a pipe into `tail` or a `git -C <dir> status`, and once the batch ends names the bare command,
  its rule and the rest for a call of its own. It backs the rule in Permissions of
  `~/.claude/CLAUDE.md` that runs an allowed command bare.
- The `PreToolUse` hook `~/.claude/hooks/safeguard-step-ask.sh` asks the user before a Bash, Read
  or Grep call on Opus 5.5 or Fable 5.2 reads a private key or certificate, the keychain's secrets,
  a licence, serial or DRM check, or a firmware or disk image, and names the move to Sonnet 5.5.
  It backs the rule on safeguard flags in the `models` skill.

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
