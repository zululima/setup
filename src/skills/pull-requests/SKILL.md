---
name: pull-requests
description: Procedures for a pull request: the bug shown first, body, How to verify, reviews, merge, pictures and issues, and the About settings of the user's repository. Load before starting work on an issue, and before opening, editing, reviewing or merging a PR, writing its test steps, capturing pictures for one, opening a GitHub issue or changing one's body or assignees, or creating or publishing a repository of the user's or adding a new part to one.
---

# Pull requests

These procedures sit beside the Pull requests rules in `~/.claude/CLAUDE.md`, which still hold:
drafts only, one draft PR per issue and every other change on one already open, and never post on
GitHub.

## Steps with a file of their own

Read the file beside this one before its step, unless this session read it since its last
compaction:

- `issues.md`, Starting on an issue and Issues: before work on an issue, and before opening one or
  changing its body or assignees.
- `steps.md`, the rest of How to verify and Sites in more than one language: before writing, giving,
  running or checking test steps, and before a PR on a site served in more than one language is
  handed over or pushed to.
- `review.md`, A fresh review, Reviewing a PR and Merging: before opening or reviewing a PR, saying
  what you think of one or merging one, or offering to or listing its merge as a step.
- `pictures.md`, Screenshots and recordings: before the reply that opens a PR, or reports a push to
  one, that changes what a page shows, and before capturing a picture or recording a video.
- `repository.md`, The repository: before creating, forking, renaming or publishing a repository of
  the user's, offering or adding something new to one, changing its settings, licences, top picture
  or layout, or making a release.

A new rule for one of these steps goes into its file, which keeps this one under 19,000 characters,
below the 20,000 a compaction gives back whole.

## Opening

- Public and upstream repositories: never name a downstream project, its client or its customer. Say
  "a downstream project". Redact them in quoted prompts with square brackets, and redact absolute
  paths and container names that carry them.
- Public text, such as a GitHub issue or a pull request, uses made-up examples and leaves out the
  user's shops, orders, prices and other private details, in quoted prompts too.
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
- GitHub notifies the owner of any `@name` in a PR, an issue or a comment, a review the user pastes
  included, so a bare `@name` stands only for a login the user means to notify. A role, a
  placeholder or code, such as `@reviewer` or `@types/node`, goes in backticks or loses its `@`,
  also when copied from project files.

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
- Where a review bot such as CodeRabbit comments on a PR of the user's, each push to it is followed
  by `sleep 60 && gh pr checks <n> --watch` with `run_in_background`: the bot's review is no
  workflow run that `gh run watch` could follow, and the bot may post no new one. The session then
  reads the unresolved threads and fixes, without asking, each finding that holds. It asks only
  about one that needs a new rule or a changed design.
- After a commit that answers review threads, read the PR body against each thread. The summary
  sentence and the list are rewritten when they no longer cover the PR. A fix that changes what a
  page shows gets a new video only when the user asks for one, as Screenshots and recordings in
  `pictures.md` says.

## How to verify

- A PR of the user's, in every repository, carries no test steps, since a reviewer's Claude Code
  works them out from the issue, the diff and the repository's agent instructions and docs. The
  template's section on verifying the change, where it has one, holds only the video of a PR that
  changes what a page shows, as Screenshots and recordings in `pictures.md` says, and a discovery
  made while building it that no such source gives, such as a data state the seed lacks or a backend
  quirk the check runs into, in a sentence or two, never as a step. They stand where the section
  stood, without its heading and the comment under it, since a heading is too large for a sentence
  or two. A PR with neither leaves the section out. The session works out the steps and runs them
  itself, and the user checks the PR from its video, with no review page. The rest of How to verify,
  in `steps.md`, holds for those steps, for steps given in chat and for checking the steps of a PR
  another author opened.
- No session builds a review page, for a PR of the user's or in a review of another author's. The
  user checks a PR of their own from its narrated video, made as Screenshots and recordings in
  `pictures.md` says. The reply of the session that opens a PR, or pushes a commit that changes what
  a reviewer would check, gives the checks it ran with their results, and no step list and no page
  address.
- The PR body, its steps and everything else an agent reads or works from are in English, since
  models work best in English, unless the repository's agent instructions give the PR description
  another language: then the summary, the list of changes and the notes under them are in that
  language, written in it from the facts, while the closing line keeps GitHub's English keyword, the
  only kind that closes an issue, and quoted prompts stay as typed.
- Where someone else reviews the repository's PRs, as its project memory or the user says, the user
  still checks the change first, from its video. Before opening the PR, the session reads the
  project memory note on who reviews which PRs. The reply that opens the PR, or the first one after
  its checks pass, also asks whether the session marks it ready and requests that person's review,
  also when the issue keeps work outside the PR.
