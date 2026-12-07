---
name: pull-requests
description: Procedures for a pull request: the bug shown first, body, How to verify, review page, merge, pictures and issues, and the About settings of the user's repository. Load before starting work on an issue, and before opening, editing, reviewing or merging a PR, writing its test steps, capturing pictures for one, opening a GitHub issue or changing one's body or assignees, or creating or publishing a repository of the user's.
---

# Pull requests

These procedures sit beside the Pull requests rules in `~/.claude/CLAUDE.md`, which still hold:
drafts only, one draft PR per issue and every other change on one already open, and never post on
GitHub.

## Starting on an issue

- A session that starts on an issue reporting wrong behaviour shows the bug before it changes any
  code, on the base branch its branch starts from: a test that fails on the behaviour the issue
  names, not on a missing import or function, where the repository has tests that can reach it, and
  otherwise the fewest steps on the running stack or in Claude in Chrome, with a screenshot or the
  output that shows the wrong behaviour. The fix lands with that test, which then passes. The reply
  that reports the fix names the test and the failure it gave before the fix, or gives the steps and
  the picture, which the PR body shows as the state before the fix.
- When the bug does not show with the issue's steps on the repository's seed data, once the issue's
  comments and the sources the project's memory lists for it have been read, the session writes no
  fix: a fix for a bug nobody has shown cannot be checked. Its reply says what it ran and what it
  saw, and the next-step box asks the user what the issue needs.
- An issue that asks for something new has no bug to show first: the before pictures of the screens
  it changes, taken on the base branch before the first code change as Screenshots and recordings
  says, show where it starts from.

## Opening

- Public and upstream repositories: never name a downstream project, its client or its customer. Say
  "a downstream project". Redact them in quoted prompts with square brackets, and redact absolute
  paths and container names that carry them.
- Remote layout decides the flow. If the repo has an `upstream` remote, it is a fork checkout:
  `origin` is the user's fork and `upstream` is the canonical repo. If there is only `origin`, the
  user has write access and works on it directly.
- Fork checkouts: the user has read access on the upstream repo. Branch from `upstream/<default
  branch>`, push to `origin`, and open the PR against the upstream repo. Switch the checkout back to
  the branch it was on afterwards.
- In a fork checkout, resolve the GitHub handle at runtime with `gh api user --jq .login` (never
  hardcode it) and open the PR with `--repo <upstream-owner>/<repo> --head <handle>:<branch> --base
  <default branch>`. In a direct checkout, open it with `--head <branch>`.
- Upstream PRs only when asked. First check what is already open with `gh pr list --repo
  <upstream-owner>/<repo> --author @me` and prefer adding to an open PR.
- A change on the branch of the PR in play to a file every branch of the repository reads, such as
  the pull request template, `AGENTS.md` or `CLAUDE.md`, the test runner's config or the git hooks,
  stays in the PR in play like any other, and no reply offers to move it to a PR of its own. It
  holds nowhere else until the PR merges, so the reply that commits it says so, and until the merge
  a memory note or reply about it names the PR it waits on, never a date it holds since.
- A change that has to reach code another open PR adds, moves or rewrites, such as an entry in a
  menu the other PR creates, is never left to whichever of the two lands second. Before a PR opens,
  and in every review of one, list the open PRs that touch any of its files, fetch each head from
  `refs/pull/<n>/head`, and simulate the landing of this PR and each of them in both orders, the way
  the repository lands PRs: `git merge-tree --write-tree` of the first head onto the base branch's
  remote-tracking ref, `git commit-tree -S` of that tree with the ref as its parent, and the head as
  a second one where the repository keeps merge commits, then `git merge-tree --write-tree` of the
  second head onto that commit. Read the shared code in each result tree, not only the exit status.
  When an order conflicts or leaves the shared part undone, the PR body says so in the landing note
  that The body places and names the order it recommends, and the follow-up change waits on a pushed
  branch of its own for the PR that lands second, built on the two combined, with the repository's
  verify command and end to end run passing there. A review reports such an order as a finding.
- Before a PR opens and before each push to it, read every guide the repository's `AGENTS.md` or
  `CLAUDE.md` links for what the PR changes, such as a translation or release guide, and check the
  PR against each check the guide lists. Fetch the base branch too and run the checks that compare
  the branch with it, such as a test that every locale has the default locale's keys, on the branch
  merged into the base as it stands then, since a reviewer reads that combined tree and counts a gap
  the base's newer commits open as a finding. When that tree fails, the branch takes the base as it
  already does, by merge or rebase, and the same push carries the fix. A PR that adds something
  every build ships, such as a locale or an app name, is followed through each build variant and
  distribution channel the repository defines, such as staging and production or a store bundle and
  a direct download, and each must show it.
- Never add `Co-Authored-By: Claude`, "Generated with Claude Code", or any Claude or Anthropic
  attribution to commits, PR bodies, or issues. The `attribution` setting also enforces this.

## The body

- Claude's part of the body is, in this order: the one sentence on what has changed, a list of the
  changes, the line that closes issues (`Closes #n`, with any related documents), the landing note
  when there is one, the two blocks below, then the rest of the repository's pull request template
  filled in as described further down. Nothing else: no free-form summary or test plan outside that.
  The sentence, the list, the closing line and the landing note stand on their own, without a
  heading, even where the template gives them sections of their own. Without a template the body
  ends after the blocks and the user writes the description.
- The list of changes under the sentence is built from the PR's final diff against its base, from
  the merge base to the head; the commits only help to understand intent. One short bullet per
  meaningful change, or per group of related ones, saying what it does and, when that helps the
  reviewer, why. No file names, paths or line numbers, and no detail the diff already shows unless
  it explains a behaviour or a decision. Tests, translations and documentation stay out unless they
  are a purpose of the PR. Uncommitted changes are left out. The list is rebuilt with the sentence
  whenever a push changes what the PR does.
- The closing line names the parent of a closed issue too when this PR closes the last of its
  sub-issues still open, since GitHub leaves a parent open after its last sub-issue closes. The
  issue's `parent` and that parent's `subIssues` with their states come from `gh api graphql`, and
  the check runs again whenever the closing line is written or the body refreshed, as a sub-issue
  may close elsewhere in the meantime. A parent whose body names work that none of its sub-issues
  covers stays off the line, and the reply says why.
- The landing note is there when the landing simulation under Opening finds an order that conflicts
  or leaves shared code undone. It is one short paragraph: the other PR by number, what each order
  leaves (the conflicting files, the part still undone), the order recommended, and the branch that
  holds the follow-up change for the PR that lands second. It is rewritten whenever the body is
  refreshed, and dropped once the follow-up change is in the PR that lands second or the other PR
  has closed.
- When a PR, draft or not, closes an issue, assign the user to that issue, with `gh issue edit <n>
  --add-assignee <handle>` and the handle from `gh api user --jq .login`. Do it when the PR is
  opened and again whenever its `Closes` list changes, and skip the issue silently when the edit is
  refused for lack of permission. The board then shows who holds the work without a separate step.
- A PR gets the repository's label for its kind when it opens, picked from `gh label list` by each
  label's description: with GitHub's default labels, `enhancement` for a `feat` title, `bug` for a
  `fix` and `documentation` for a `docs`, and none where no label fits, such as for a `test` or a
  `refactor`. Set it with `gh pr edit <n> --add-label <name>`, and change it when the title's type
  changes.
- The two blocks come straight after the closing line, or the landing note, and above the rest of
  the template. They are a TL;DR for the reviewer.
- First block: a fenced code block holding the URL of the public configuration repository described
  under Public configuration repository in `~/.claude/CLAUDE.md`, pinned to a commit as `<repository
  URL>/tree/<full hash>`, so teammates can read and copy the rules the body was last checked
  against, not ones changed since. Take the repository URL at runtime from the checkout's `origin`
  remote, with `git -C ~/Projects/setup remote get-url origin`, rewritten from the SSH form to https
  and without the `.git` suffix, and the hash from `git -C ~/Projects/setup ls-remote origin HEAD`,
  the commit GitHub serves as the default branch, never from memory or from a local commit not
  pushed yet. A PR in a repository whose GitHub owner also owns the repository of a copy that
  `sync-mirrors.txt` beside `sync.sh` lists links that copy instead, which the owner's members can
  open with the files only the copies hold: `<its repository URL>/tree/<full hash>/<directory>`,
  with the URL and hash taken the same way from the `origin` of the checkout that holds the copy,
  and the directory from `git -C <copy> rev-parse --show-prefix`. Every edit of the body takes the
  hash again, and a push to the repository edits each open PR that carries the block and pins a
  commit older than a change to `CLAUDE.md`, this skill or the `commit-messages` skill, as the
  `mirror` skill says, so the block names a commit that holds the rules the body was last checked
  against. A code block and not a Markdown link: a link's visible text can differ from where it
  goes, while a URL the reader pastes is one they see in the address bar before they go.
- Second block: `<details><summary>Prompts behind this PR</summary>`. Its first line names the
  model and effort level the session ran with, for example `Model: claude-fable-5-1, effort:
  medium`. Take them, and the prompts under it, as the bullet on printing the prompts in the
  `commit-messages` skill says, never from memory. Then number every prompt from the session in
  order and quote each verbatim, typos and lowercase included, as a `>` blockquote (`**1.**` on its
  own line, then the `>` quote). Include prompts that produced no commit. Mark answers to questions
  with a short parenthetical after the number, such as `**2.** (answer to: shall I build it?)`.
  Under each quote, after a blank line, comes the `Reply:` line that the print gives it, redacted as
  the prompt is.
- Add a prompt about the change under review to the PR's prompts block in the same turn it is
  answered, whether or not anything is committed. Refresh the prompts block again after every commit
  and push, and at the first edit of the body in a later turn, which gives the prompt answered last
  time the `Reply:` line it lacked.
- Directly under the model line, before the first prompt, a nested
  `<details><summary>Abbreviations</summary>` block lists every abbreviation used anywhere in the
  quoted prompts with its expansion, one per line, so a reader who does not know one can open
  the list and check. When the prompts use none, leave the block out.
- Where the PR is read on a site that shows `<details>` as text, such as an ngit PR's cover note on
  gitworkshop.dev, neither block uses it: the prompts block opens with a bold `**Prompts behind this
  PR**` line, the abbreviations follow a bold `**Abbreviations**` line as one bullet each, and since
  nothing folds them, the prompts block goes last, after the rest of the body.
- Pasted text inside a quoted prompt is replaced by a bracketed description, as the commit
  message rules say. The prompts may come before the rest of the body here, unlike in a commit.
- Leave out meta prompts: anything about Claude Code itself, its memory, `~/.claude/CLAUDE.md`, or
  how PR bodies are laid out in general, even when the same prompt also asks for a small fix to the
  PR. Only prompts about the change under review belong in the PR, and a prompt that adds to or
  corrects what this PR's body says or shows, such as a step, a picture or an upload, is one of
  them: the body edit that answers it adds it to the prompts block. A prompt mainly about the change
  keeps that part, and its meta part becomes a bracketed note such as `[a question about Claude Code
  settings left out]`.
- Below the blocks, fill in the rest of the repository's pull request template when it has one.
  Look in `.github/` for `pull_request_template.md` or `PULL_REQUEST_TEMPLATE.md`, a
  `PULL_REQUEST_TEMPLATE/` directory, and the same names at the repository root and under
  `docs/`. Keep the template's headings, comments and order, apart from the summary and the issue
  links, which go to the top as above, and answer each section briefly, apart from a section on
  verifying the change, which How to verify below fills without its heading. A section that asks a
  yes/no question with a checkbox for each answer, such as "Added tests?" or "Is documentation
  up-to-date?", keeps only the box that applies, ticked, and the other box's line is deleted rather
  than left empty: nothing more when the answer is yes, one sentence saying why when it is no. `gh
  pr create` applies the template only when it composes the body interactively. `--body` and
  `--body-file` replace it silently, so the body file has to contain the template text.
- To change the body, read the live one into a file with `printf '%s' "$(gh pr view <n> --json body
  --jq .body)" > <file>`, edit it there, write it back with `gh pr edit <n> --body-file <file>`, and
  re-read to confirm. The command substitution drops the newline `--jq` prints after the body, which
  `--body-file` would keep as one more blank line on every edit, and any that earlier edits left.
  Outside the blocks, change only a template answer that a later commit made wrong or left
  incomplete, and keep every edit the user has made there.
- A review finding is answered by the commit that fixes it, and once that commit is pushed the
  session resolves the finding's thread itself. The reply to the user lists, per thread, what
  changed, in which commit, and that the thread is resolved, so the user can still answer it or open
  it again.
- After a commit that answers review threads, read the review page against each thread. A fix that
  changes what a screen shows gets a before and after pair, or a new after picture in the pair that
  already shows that screen, and the summary sentence and the list are rewritten when they no longer
  cover the PR. A fix nothing on screen shows needs no pair.

## How to verify

- A PR of the user's, in every repository, carries no test steps, since a reviewer's Claude Code
  works them out from the issue, the diff and the repository's agent instructions and docs. The
  template's section on verifying the change, where it has one, holds only the video of a PR that
  changes what a page shows, as Screenshots and recordings says, and a discovery made while building
  it that no such source gives, such as a data state the seed lacks or a backend quirk the check
  runs into, in a sentence or two, never as a step. They stand where the section stood, without its
  heading and the comment under it, since a heading is too large for a sentence or two. A PR with
  neither leaves the section out. The steps the session works out go into the overlay of the PR's
  review page, which stays a local file and never goes into the PR, since GitHub serves an attached
  HTML file as a download. The rest of this section holds for those steps, for steps given in chat
  and for checking the steps of a PR another author opened.
- Test steps for a change under review, on its review page or given in chat, end with the last
  check. No step switches the checkout back to the branch it was on before: the next review's
  checkout replaces the branch anyway, and where to go next is the reader's call. Automated checks
  come first, the verify command and then end to end, and the manual pass comes last, unless the
  user says otherwise: a failing spec shows before the slow part, and end to end never follows the
  manual steps.
- The automated part is two command steps, each one fenced block joined with `&&`, since each
  is a sequence that should stop at its first failure. The first, run in a tab of its own,
  fetches, switches to the branch, updates the submodules and starts the stack. The second, in
  another tab, runs whatever the stack needs after a switch (a cache clear, a build), the verify
  command and the end to end run. Both run in a subshell that opens with `cd` into the checkout, as
  in `(cd ~/Projects/<repo> && git fetch --all --prune && ...)`, since the reader pastes them into a
  new terminal, which starts in `~`. The manual steps follow them.
- The reader of a verify step is at a terminal and pastes, so a step without its block sends them to
  look the command up.
- A command step needs nothing the session left on the machine, such as a container volume of
  installed packages or a build it ran, since a cleanup can remove it before the reader runs the
  step: the step installs or builds what is missing itself. A step that starts a server publishes it
  on the same port inside and outside its container, so the address the output prints is the one the
  reader opens, and no step tells the reader to ignore an address the terminal prints.
- A session that works in a worktree of its own detaches it from the PR's branch, with `git switch
  --detach` there, before the reply that hands over the steps or the review page: git refuses to
  switch the reader's checkout to a branch another worktree holds, so the first step fails.
  `build.py` checks this and exits 1, naming the command, while a worktree still holds the branch.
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
  take the order of fields and clicks from it, so a dialog that shows type, then name, then
  company is filled in that order and never in the order the step's purpose brings them to mind.
  Items a step names from a list on screen, such as the rows a search leaves, come in the order the
  screen lists them. Every control is named by the label the reader sees, in bold, in the locale the
  app renders (the catalog's `msgstr`, or the `msgid` when that is empty), never by what it does for
  the flow: click **Add item**, search for `C` and click its card, not "pick an item"; the row's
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
  review page copies it with one key, while a short word such as `a`, `herv` or `company1` stays
  inline. Every value the reader types stands in inline code wherever a step names it, in its
  translation on the review page too, so it reads as data to enter and never as a word of the
  sentence: type `a` in **Name**. Bold stays for the labels on screen alone. Every action the reader
  takes is written down, also the ones that feel obvious: copy the address before pasting it, open
  the new tab before pasting into it, log in again after logging out. A step never relies on
  something the reader has not been told to do. A step that opens a page gives its full local
  address, such as `http://localhost:3000/items`, in a `text` block of its own under the step, never
  the page's name alone and never inline, so the reader copies it in one click instead of hunting
  through the navigation. Steps run in the order their data needs, deletions last. A step that uses
  a seeded record says it comes from the seed and what to type to find it. Where the screen shows a
  stand-in, such as placeholder data, a mock or an unwired part, or a part that ignores the step's
  input, the step says so. A limitation found while building goes into its step, not only into the
  reply.
- The user checks a PR of their own on the review page that Reviewing a PR describes, built from the
  steps the session works out, as the overlay's `added_steps`, and the before and after pairs in its
  `compare`. The session that opens a PR, or pushes a commit that changes what a reviewer would
  check, builds the page in the same turn with the checks it ran as the overlay's results, and its
  reply ends with the page's address as a review's reply does.
- Each step of the page shows alone on the screen, so each explains itself: a before and after pair,
  and a manual step that reaches a screen the PR changes, opens with two or three plain sentences on
  what the PR changed there and why, the why taken from the issue, a tester's report or whatever the
  change answers, before what the reader does or should see. A command step says what its check
  proves about the change.
- The review page is in Finnish, for the people who read it. The PR body, its steps and everything
  else an agent reads or works from stay English, since models work best in English, unless the
  repository's agent instructions give the PR description another language: then the summary, the
  list of changes and the notes under them are in that language, written in it from the facts, while
  the closing line keeps GitHub's English keyword, the only kind that closes an issue, and quoted
  prompts stay as typed. For the steps on the page, the session writes the steps in English as
  above, then once per build translates each step's title and text, and each finding and added step,
  into the overlay's `fi`, as `build.py` describes, keeping commands, addresses and values in their
  blocks as they are. The translation is only for the page: no session reads it or the page back,
  and a later build translates the English again.
- Where someone else reviews the repository's PRs, as its project memory or the user says, the user
  still checks the change by hand first, so the session builds the page and the reply ends with its
  address as for any other PR. Before opening the PR, the session reads the project memory note on
  who reviews which PRs. The reply that opens the PR, or the first one after its checks pass, also
  asks whether the session marks it ready and requests that person's review, also when the issue
  keeps work outside the PR.

## Reviewing a PR

- A check or review the user asks for on a PR whose author is the user, such as of its links or its
  pages, ends with the fixes the session would recommend committed and pushed to that PR's branch in
  the same turn, and the reply lists each fix with its commit, so a no costs one revert. A prompt
  that asks a question, for thoughts, a yes or no or a why, or says to change nothing yet, gets an
  answer only. A fix the request, the code or a source cannot settle, such as a choice between two
  layouts, is asked as under Running things in `~/.claude/CLAUDE.md`, and a step beyond the branch,
  such as a merge or a change outside the repository, stays a proposal. A review of a PR another
  author opened, on a branch the user cannot push to, stays findings for that author, as this
  section says, and no session pushes to that author's branch, a fix it has made and tested
  included: the fix goes into the finding as the change the review would make, for the author to
  commit. Where the user can push to the PR's branch, as `.permissions.push` from `gh api
  repos/<owner>/<repo>` shows for a branch in the base repository, or `maintainerCanModify` with
  that permission on the base shows for a fork, or where the repository's project memory says its
  reviewers fix findings themselves rather than send them back, the review commits each fix on the
  PR's branch in the checkout in the same turn and tests it, and its next-step box asks whether the
  session pushes them to the author's branch. No reply there tells the user to pass the findings to
  the author.
- A PR review switches the checkout to the PR's branch and leaves it there, runs the two command
  steps above itself, and checks the PR's manual steps against the screen, or where its body holds
  none, the steps it works out as How to verify says. "Here" or "only" in a review prompt limits
  where the reply goes, never what runs. Right after the switch it binds the PR under review with
  `bind_pr`, and before each reply it reads `get_status` from the `ccd_pr` tools and unbinds with
  `unbind_pr` any other PR it reports, so the sidebar row shows the PR under review: the app keeps a
  PR the session inherited from the checkout or from the session that started it, such as the
  previous review's.
- The steps the reader follows go on a review page, never into the reply, so they cannot drift from
  what the PR holds. Build it with `review-page/build.py` beside this skill, run in the checkout as
  `python3 -I ~/.claude/skills/pull-requests/review-page/build.py <owner/repo#n> --review
  <overlay.json>`. It writes the page to `.reviews/<repo>-<n>.html` in the checkout, a folder it
  adds to the checkout's `.git/info/exclude` so git never sees it, and it is a local file, never an
  Artifact. The script takes any steps the PR body's How to verify? holds, as GitHub holds them,
  embeds the PR's screenshots, downloaded with the `gh` token, and adds from the overlay the
  review's results, its findings, the steps it adds, which are all the steps of a PR whose body
  holds none and then stand under Steps rather than Added by the review, the pictures its `shots`
  gives a step, and the before and after pairs, each a step with a slider whose line the reader
  drags, or takes all the way with the arrow keys, the right one showing the after picture whole and
  the left one the before picture, as time reads left to right, with the before and after tags at
  the top on either side of the line, moving with it, and the tag of a picture shown whole in the
  middle. The findings come first, as steps, so the reader can request changes before the manual
  pass, then the pairs. A finding fixed during the review carries `fixed` with its commit and stays
  off the page, since the reader has nothing left to do about it; the reply names the fix. A
  result's name says in plain words what ran, such as manual steps replayed by a script, and its
  detail is a few words, what ran on which head with what count, such as 119 of 119 on abc1234, and
  the script refuses a longer one. The browser tab reads Review PR and the number, with a tick for
  an icon. Checks that failed or did not run and the count of open findings go in a box above the
  steps, and a review where all is well shows none. The page numbers its steps from 1 across all
  sections and opens on the first step not done, so its keys work at once. Enter ticks the step and
  moves to the next one, and Shift+Enter moves to the previous one, each scrolled to the top of the
  window, alone on the screen with nothing of the steps before or after it in view, and a section's
  first step brings the section's heading and note along. The up and down arrows move the same way
  without a tick, `x` clears a tick or sets one and stays, `c` copies the step's first command or
  address and `o` opens its screenshot. The current step lists these keys under its title, the up
  and down arrows aside, with the arrow keys drawn as arrows rather than named, and its first block
  says that `c` copies it, so the page has no key list of its own. The steps take the whole width of
  the window, under the PR's name, which scrolls away, and a thin progress bar, which stays. A
  step's screenshots are as large as the window allows: the page tries the step's text beside them
  and under them in columns, keeps the layout that shows them largest, and leaves no room empty that
  a larger screenshot or the text could fill. An address in a `text` block is a link on the page.
  The ticks live in the browser's storage for that file, so a later review of the same PR rebuilds
  the page at the same path and they stay; the session cannot read them, so the reader says how far
  they got.
- The reply gives the results of the verify command and the end to end run, then the findings and
  the fixes made, and no step list of its own. Where the review ends with a review to paste, as
  below, the findings stand only there. It ends with the PR's page on GitHub, as a link whose text
  is the whole address, and under it the review page's `file://` address, with the full path from
  the root, in a `text` block of its own, which the user copies into Firefox's address bar, as
  `~/.claude/CLAUDE.md` says for every local page. The block is the last thing before Prompt
  feedback, where the reader's eye is when they go to copy it. A reply that leaves the user nothing
  to do on the PR, such as one that hands it to another reviewer or says the session can be
  archived, gives the PR's page alone and no review page address: the page is for the user's own
  pass over the steps, so its address reads as work still waiting.
- Once no finding of a review of a PR another author opened is left open, the reply asks in its
  next-step box whether the session approves and merges it, naming any PR the merge waits on, such
  as the one that holds its base branch, unless the PR's reviews or comments name someone else to
  merge it, as Merging says. Approving and merging are never listed as the user's steps: the session
  takes both on the yes, the approval with no comment unless the session fixed findings on the PR's
  branch, as the bullets below say.
- A review of a PR another author opened, on a branch the user cannot push to, ends with the review
  the user posts on GitHub, in one fenced `text` block whose fence has four backticks, so the blocks
  inside it stay whole. It is in the user's voice there, lowercase and terse, with code, paths,
  commands and quotes keeping their case. It opens with the line `Model: <id>, effort: <level>`,
  from `get_session` with `self`, and the line `commit reviewed: <full hash>`, then gives each
  finding with its severity, what goes wrong, its reproduction with each command in a fenced block,
  and its fix, and ends with the prompt for the author's setup that the next bullet describes. The
  reply lists posting it among the user's steps, and the later approval carries no comment.
- A review with findings on a PR another author opened gives a prompt for that author's own agent
  setup, fixed findings included, after one line that asks the author to paste it into their agent.
  It opens with "Add these rules to your agent setup, where the rules load in every session", naming
  Claude Code or the author's other harness in place of "agent" where the PR body, its commits or
  the project memory shows which one, never with "my": it goes out under the user's name, where a
  first person reads as the user's own setup, and any other text for someone else posted under the
  user's name speaks of that person's things as theirs the same way. It tells their agent to add,
  generalised past the case, the rule or check that would have caught each finding before the PR
  opened, each with the case that prompted it, and to commit it where their setup is kept, named
  where a source shows it.
- A review whose findings the session fixed on the PR's branch approves with that prompt as its
  comment, so the author pastes it and their setup learns from the review: the line that asks the
  author to paste it, then the prompt in a fenced `text` block. The user's yes to approve and merge
  covers the comment, so the session posts it with the approval and asks nothing more about it.
  Right before the approval it reads the PR's comments again, and when the user has posted the
  prompt there themself, it approves with no comment. While `~/.claude/hooks/no-github-posts.sh`
  refuses it, the session approves with no comment and merges, and the reply says so first, then
  gives the PR's address and the comment in a `text` block for the user to post there as a comment.
- Where the PR's steps fall short, the overlay's `added_steps` put the fix on the page, marked as
  added by the review: the two command steps when the PR lacks them (an empty `after` puts a step
  before the PR's first), a step for a change the PR's steps skip, and the bug steps below. They
  take the standing form above, from the screen, and a step that runs a command carries it in a
  block under it. Open every picture of the PR at full size before checking its step against the
  screen.
- Before a PR is opened and in every review, check it against what people asked to change on the
  repository's PRs of the last 30 days, leaving out bots and Copilot's reviews. `gh pr list
  --state all --search 'updated:>=<date>' --json number,url,reviews` gives the review bodies, and
  `gh api --paginate 'repos/<owner>/<repo>/pulls/comments?since=<date>'` and the same with
  `issues/comments` give the inline and conversation comments. A correction counts wherever it
  applies to what the PR changes, also one made about another page, such as where a back link
  lands or how a field looks. Before opening, fix each miss on the branch. In a review each miss
  is a finding that quotes the comment and links it, and the overlay's `results` carry the check,
  with how many corrections applied and how many of those the PR follows. A correction about the How
  to verify section is left out of a review, as the last bullet says.
- Each finding carries its severity, high, medium or low. Every finding that is not low gets the
  shortest reproduction that shows it, so the reviewer can send the author back to fix it before
  reviewing anything by hand: from the stack running the PR's branch on its seed data, the fewest
  numbered steps that bring the bug out, then what happens, what should happen instead and, when the
  review found it, the code that causes it, as GitHub markdown in a fenced block under the finding,
  in the reply and in the overlay. The reproduction is run here as written before it goes in.
- Every bug the review finds has a step on the page where the reader sees it: an added step right
  after the step that reaches the state, opening with "Bug (finding n):", that gives the clicks that
  bring the bug out, then what the screen shows and what it should show instead. The finding's
  `step` names it, so the reader can go from either to the other. The bug's step undoes any change
  the later steps do not expect. A bug nothing on screen can show, such as a race or a path no click
  reaches, says so in its finding.
- A review says nothing about the PR's How to verify section, in the reply or on the page: no
  finding, no `missed` entry and no command steps or step text written for the PR's body. Where
  those steps fall short, the added steps above give the reader what they need without comment, and
  the review to paste, or the reproductions where there is none, stay the one thing in the reply
  written for the author.
- A reply that suggests the next PR review, such as once the PR before it is merged, suggests it in
  a session of its own, never as more work in this session: a next-step box question, as the models
  skill says, and on the user's yes a `start_session` call with the whole brief. Before it suggests
  one, it reads `list_sessions`: a PR whose review a session already holds, running or not, is never
  suggested, and a session still running a review in the same repository holds its one stack, so the
  reply then suggests no review at all and names that session instead. A next PR named in the
  session's brief is checked the same way, since the brief predates the sessions started since.
- A review or comment on a PR that a session drafts over more than one turn is read against the PR
  again in the turn that hands over its final text: the PR's state, its title and each point the
  text calls open, since the author may have pushed, fixed or merged in the meantime. A point fixed
  since is dropped, and a PR merged since gets a comment in place of a review that asks for changes.

## Merging

- Whoever a PR's reviews or comments name to merge it merges it. Before a session merges a PR,
  offers to, asks whether it approves and merges one or lists its merge as anyone's step, it reads
  every review body and comment on the PR, not only the review states. When one names someone else,
  such as a review that tells the author to fix and merge when happy, the session neither merges the
  PR nor offers to, and names that person as the one the merge waits on.
- Delete the head branch of every PR a session merges, on GitHub and in the local checkout: `gh pr
  merge` gets `--delete-branch`. A local branch the merge leaves behind, such as when it ran with
  `--repo` outside the checkout, goes with `git branch -D` once the PR shows as merged, and the
  reply names its last hash, so `git branch <name> <hash>` brings it back.
- A check a repository runs before a merge on the branch with the default branch merged in, on a PR
  another author opened, runs on a local merge commit that is never pushed, since no session pushes
  to that author's branch. GitHub's squash merge lands the same tree when it reports no conflict.

## Screenshots and recordings

- Each screen a PR of the user's changes gets a before and after pair: a PNG of the base branch,
  taken on a freshly started stack before the session's first code change, and a PNG of the PR's
  branch, of the same part of the screen at the same viewport and clip, so the two are the same
  size, which `build.py` checks. The pairs go into the overlay's `compare` from the PR's drafts
  folder and onto the review page alone; the PR body holds no picture. A pair missed before the
  first change is taken before the page is handed over, the before picture from a checkout of the
  base branch such as a worktree, and `build.py` refuses the page of a PR whose body holds no steps
  while its overlay has neither `compare` nor `no_pairs`, the reason it has no pair, such as that it
  changes no screen. A manual step given in chat gets a screenshot of the state it describes, so the
  reader sees what should happen before acting. A PR that changes what a web page shows also gets a
  narrated video of the change, a draft PR too, made with the installed skill that records story
  videos, as its `SKILL.md` says, in the turn that opens the PR, with the pairs. Where no such skill
  is installed, or the change shows only where it cannot record, such as in a phone app, a recording
  comes on top only where motion is the point, or where the change is visual and the repository asks
  for one, in its pull request template or in the agent instructions it keeps in context
  (`AGENTS.md`, `CLAUDE.md`). A repository may keep such asks out of the template so the body
  carries only what a reviewer reads, and they bind as much there.
- Capture them from the local stack on fixture data with a scratch Playwright script in the
  scratchpad, on the repository's Playwright install, never a config change in the repository: one
  PNG per side of a pair, or per manual step given in chat, named after the screen or the step, with
  `before` or `after` in a pair's names. A recording without the video skill is a WebM made with
  `slowMo` of about 400 ms on the browser launch and a pause of two or three seconds at every state
  a step describes, since a Playwright run at full speed is too fast to follow. Fixture data is what
  the project's own start command leaves, so capture on a stack that no end to end run has touched
  since its last clean start: specs add records the reader's stack lacks.
- The video has one chapter per acceptance criterion of the issue the PR closes, or per screen the
  PR changes where the issue lists none, is narrated in the language of the PR body, and is recorded
  on the same freshly started stack as the screenshots. The app's UI skill, which signs in and moves
  around, goes in `~/.claude/drafts/<repository>-ui/` for every PR of that repository, and each PR's
  storyboard and video in that PR's drafts folder, never in the repository: both import the video
  skill's code, whose licence need not match the repository's. Before the upload the skill's own
  review shows no error, and its keyframes are opened with Read and checked as a picture is. With no
  transcription model, nothing checked the narration by ear, and the reply that hands over the PR
  says so.
- Each PNG holds only the part of the screen its step is about, such as the open dialog or the list
  the step changes, taken with `locator.screenshot()` or a `clip`, so it stays legible at the size
  the review page gives it. The window around that part, a dimmed backdrop, empty margins and parts
  the step does not mention are left out. A picture already taken whole is cropped to that part with
  `sips -c` and `--cropOffset` before it is uploaded.
- Open every picture with Read before it is uploaded or goes into a page, and check that it shows
  the state its step describes and nothing a freshly started stack would not show.
- Whenever a video exists for a PR and shows what it changes, upload it to the PR in the same turn
  it is made, without asking first: a reply never ends with one waiting for a go. The pictures and
  the review page stay local. Upload the video through GitHub's own editor in Chrome, where the user
  is signed in: drop the files into the PR's comment box, copy the markdown GitHub puts there, and
  clear the box without posting. Run `~/.claude/skills/pull-requests/pane-upload.sh -C
  <checkout> push
  <file>...`. It pushes the files on a throwaway branch and prints the JavaScript to run with
  Claude in Chrome's `javascript_tool` on the PR's page, which returns the markdown and clears the
  box, then `pane-upload.sh clean <branch>` deletes the branch. An error from the JavaScript is
  never worked around: a Chrome signed out of GitHub waits for the user to sign in, and text already
  in the box is the user's and stays.
- In the body, the video follows a sentence of its own as a bare attachment URL in a paragraph of
  its own, with a blank line before and after it: GitHub renders that as a player, and a URL on the
  line under text, or a `[name](url)` link, as a link. Under the player stands a line of its own
  that downloads the video, the word Download, the file's name, a colon and the same attachment URL
  as a link whose text is the whole address, as in `Download video-fi.mp4: [<URL>](<URL>)`: GitHub's
  player offers no download, and in a private repository the address it plays expires minutes after
  the page loads, while the attachment URL stays valid for everyone with access. In steps given
  elsewhere, each picture goes at the start of the step it shows, never on the line with the number:
  that line holds the number and one short clause naming what the picture shows, the picture follows
  on its own line under it, indented to the step, and the step's text comes after the picture. Write
  the body back with `gh pr edit`.
- Redo the pairs after every push that changes what is on screen, the way the prompts block is
  refreshed, so no reviewer judges a stale picture, then rebuild the review page, and record the
  video again where it shows the change, its new URL in place of the old one.

## Issues

- A GitHub issue the session opens, in any repository, is first filled in on that repository's
  new-issue page in Claude in Chrome: the title and every field of its form or template, with
  nothing submitted. The tab stays open on it, and the reply names that tab and the account the page
  is signed in as, read from the page. The issue is created only on the user's go after that, with
  the page's own submit button, so what goes out is what the user saw.
- An issue the session opens carries the prompts behind it, as a PR body does: a
  `<details><summary>Prompts behind this issue</summary>` block at the end of the body, below the
  fields of the repository's issue form or template, built and redacted as the prompts block of a PR
  body is. A later prompt about the issue, such as one that changes its body or its assignees, is
  added to the block in the same turn, with the body read and written back as a PR body's is. An
  issue someone else opened keeps the body they wrote.

## The repository

- A repository a session creates for the user gets the visibility the user named. When they named
  none, the next-step box asks public or private before `gh repo create`, and says so when the owner
  is an organisation whose `members_can_change_repo_visibility`, as `gh api orgs/<org>` gives it, is
  false: there only an owner can change it later.
- The user's own repositories on GitHub turn off Releases, Packages and Deployments in the About
  dialog in Claude in Chrome, each one the repository has none of, and carry a few short topics, a
  word each where one does, that fit one line of the sidebar. The description is as short as it
  takes, one line if need be, for About and Languages to show without scrolling at 1440x730.
- The user's own software, every repository of theirs and a store listing alike, takes
  AGPL-3.0-or-later for its code, in `LICENSE`, and CC BY-SA 4.0 for the rest, such as the README,
  docs and images, in `LICENSE-PROSE`, unless the user names another licence. Both files sit at the
  repository's root, where GitHub finds each and lists both licences beside the README; under `src/`
  it finds only `LICENSE`.
- A public repository of the user's own gets a social preview image in its settings, uploaded in
  Claude in Chrome, since GitHub's own card for a link to it shows the owner's avatar: a 1280x640
  card, the size GitHub's docs recommend, of the repository's name and description, with no artwork
  the user holds no rights to. Its README opens with a banner of the same design, wider and shorter,
  about 1280x400 and drawn at twice that, since a 2:1 picture at the README's width pushes its text
  down by about 430 pixels. Both images and what draws them sit under `src/assets/`.
- A repository of the user's own ships no install or uninstall script, since people install and
  remove it by asking a coding agent such as Claude Code. Its `src/installing.md` says, for people
  and agents alike, what it puts where, what it changes and how each part comes out again, with no
  step list written for an agent, and one line of the README points there. What the page describes
  is done here before it is written.
- A public repository of the user's own that a session starts or publishes keeps everything in
  `src/`, its sources, build files, resources, the README's pictures, `.gitignore`, build output and
  local keys alike, and its root holds only `README.md`, the licences and `.github/`, which GitHub
  reads only from there. Each path and command in the README names the files under `src/` and is run
  as written before the push. A private repository, and a customer's or an employer's, keeps the
  layout its tool or team uses.
