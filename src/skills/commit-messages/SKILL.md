---
name: commit-messages
description: Rules for a commit message: its parts, trailers, prompts section, 72-column wrap and PROMPTS.md. Load before writing a commit message in any repository.
---

# Commit messages

These rules sit beside `~/.claude/CLAUDE.md`. An edit of this skill made from another session
reaches a running one through the hook that the `mirror` skill describes.

- Wrap every line of a commit message at 72 columns, the subject included. Neither GitHub nor
  `git log` reflows long lines, so they break the rendering.
- Write every commit message in English, since agents read the history, a squash merge's subject
  too where the PR title is in another language: the merge keeps the title's type and scope, gives
  the description in English and sets it with `gh pr merge --squash --subject`. Only the quoted
  prompts keep the user's own language.
- Before each commit, every claim the change makes about the code, in a comment, a doc comment, a
  test's name or the message body, is read against the lines it describes, a test's against its
  assertions. It states what they do or check, and names its subject where a pronoun could point at
  more than one thing.
- Each commit is read for what it took out, with `git show -U0 <hash>`, before its push, or right
  after it where one command does both, as `sync.sh --commit` does. A removal that neither the
  request nor the change needs, such as a dropped field, a loosened check or another session's
  lines, is put back, and so is a decision of the user's that the work changed, which the reply then
  asks about. The reply names, each with its reason, a removal the user did not ask for that stays
  and a part of the request left undone.
- The message proper comes first: the subject, a blank line, then a body that says what changed
  and why. A why that rests on Claude's reading of the user's words names it as Claude's, as in
  'Claude read "make it bigger" as the font size, and the user said yes to that reading', never
  as what the user asked for, since a later session takes the body for the user's own decision.
  The prompts follow after another blank line, never before the body. PR bodies are the
  other way round, as the `pull-requests` skill describes. Trailers, such as `Co-authored-by` and
  `Reviewed-by`, come last, as a paragraph of their own after a blank line, and are written into the
  message file. A `Signed-off-by` trailer goes only into a repository whose contributing guide or CI
  asks for one, such as a Developer Certificate of Origin check, and no other commit carries one.
  The `PreToolUse` hook `~/.claude/hooks/commit-signoff.sh` refuses a commit whose sign-off does
  not match what its repository's contributing guide and `.github/workflows` ask, also when one
  message file serves commits in several repositories. Where one is asked for, it goes into the
  message file with the name and address `git config` gives. Git reads the `Abbreviations:` lines
  as trailers, so `git commit -s` alone appends the sign-off to them, and once the file holds it,
  `-s` adds no second one.
- A `git commit` runs only through `&&` after its `git add`, so an add that fails, such as on a path
  a move took away, commits nothing.
- A commit that reads its message from a file runs only after the write of that file has returned,
  never in the same batch of tool calls, and its command first checks the file's subject, as in
  `[ "$(head -1 <file>)" = '<subject>' ] && git add <paths> && git commit -F <file>`. A write that
  failed leaves the previous commit's message in the file, and the commit would take it.
- A message found wrong in a commit the session pushed is fixed in the same turn without asking:
  the commit is rewritten with its message file, checked as above, and pushed with
  `git push --force-with-lease=<branch>:<old hash>`, which refuses the push when anyone pushed
  after it. The reply names the old hash and the new one.
- A file that likely holds a secret, such as `.env`, `credentials.json` or
  `.claude/settings.local.json`, stays out of every commit. When the user asks to commit one, the
  reply warns that it may hold a secret and asks before the commit.
- Every commit a session makes is signed when git's `commit.gpgSign` is on, since GitHub shows any
  other as unsigned. `git commit-tree`, which builds a commit without a checkout, ignores that
  setting, so it always runs with `-S`, and `git log --format='%h %G?'` over the commits a push adds
  shows no `N` before the push.
- Never add `Co-Authored-By: Claude`, "Generated with Claude Code", or any Claude or Anthropic
  attribution to commits, PR bodies, or issues. The `attribution` setting also enforces this.
- When squashing a pull request, by squash merge or by squashing its commits into one before
  merging, add a `Co-authored-by: <name> <address>` trailer to the squashed commit for every human
  account whose commits are being squashed, apart from the author the squashed commit already
  carries. Take each name and address from `git log --format='%an <%ae>'` over the squashed range,
  never from memory. A squash merge on GitHub takes the PR's author, as `gh pr view <n> --json
  author` gives it, whoever merges, so that account is the one left out, and the user who merges
  gets the trailer for their own commits in the range, such as a review's fix. GitHub drafts these
  trailers in its squash-merge dialog: keep them. The attribution rule above still holds, so no
  trailer ever names Claude or Anthropic.
- When squashing a pull request, also add a `Reviewed-by: <name> <address>` trailer for every
  human account that submitted a review on it. Take the identity from that account's own commits
  in the same repository: `gh api 'repos/<owner>/<repo>/commits?author=<login>&per_page=1'`
  gives the name and address it commits under. Fall back to the account's
  `<id>+<login>@users.noreply.github.com` address, with the id from `gh api users/<login>`, and
  skip the account when neither resolves. A review alone never earns a `Co-authored-by`, an
  address never comes from another repository, and a bot never gets a trailer.
- When the user makes a change together with another person, as with a colleague who sent the text,
  figures or design it carries, the commit names that person in a `Co-authored-by: <name>
  <address>` trailer, in every repository and without an ask, and so does a commit it is squashed
  into. The identity comes from the person's own commits in that repository or the fallback address,
  as for a `Reviewed-by`. When neither resolves, the session asks the user for the person's GitHub
  login, since an address taken from a mail or a chat would be published with the history. The name
  is cut to the one the person goes by when the line would pass the 72 columns that
  `~/.claude/hooks/commit-message-width.sh` allows, since a trailer cannot wrap.
- The prompt that says to merge is a prompt about the change too. Add it to the PR's prompts
  block before merging, and to the prompts section of the squash commit, which is the commit
  that prompt creates.
- The prompt section opens with two lines. The first is
  `Prompts behind this commit, as given to Claude Code` and the second is
  `(model <id>, effort <level>):`, with the model id and effort level of the running session,
  taken as the bullet on printing the prompts below says,
  never from memory. Then come the prompts behind the change: those given since the session's
  previous commit, every prompt of the session for its first commit, and for a follow-up to a
  commit made under the same prompt that prompt again. They keep their session numbers, each on
  its own line followed by the prompt as `>` quoted lines, verbatim, typos and lowercase
  included, wrapped onto further `>` lines at 72 columns. Mark answers to questions with a short
  parenthetical on the number's line, such as `2. (answer to: shall I build it?)`. Right under
  the quote a `Reply:` line, wrapped at 72 columns, sums up what Claude Code answered: the recap
  of that turn's next-step box, or for a turn without one, such as a short answer or a terminal
  session, the first paragraph of its last message. The prompt the session is still answering as
  it commits gets none, since the commit's own body is its answer. When those prompts use
  abbreviations, an `Abbreviations:` section follows with one line per abbreviation and its
  expansion. When they use none, there is no such section.
- Text the user pasted into a prompt (a pasted block: a log, code, a file, an address, a message
  from someone else) is never quoted, in a commit message or in a PR body. Replace it where it
  stood with a bracketed description of what it was, such as `[pasted: an email address]` or
  `[pasted: 40 lines of test output]`.
- A quoted prompt or its `Reply:` line, in a commit message, a PR body or a file of prompts such as
  one a Slack post links, that gives the user's view of a named person, case or organisation, or a
  plan they may not want shared, is asked about in the closing message before the push or the
  `gh pr` call that lets anyone but the user read it, such as the members of an organisation in its
  private repository. The recommended answer puts a bracketed note in its place, such as
  `[an aside about colleagues left out]`, and publishing waits for the answer, since a later commit
  leaves the text in the history already pushed.
- Print the prompts and their heading, never retype them. The `UserPromptSubmit` hook
  `prompt-log.sh` in `~/.claude/hooks` appends every prompt to `~/.claude/prompt-log/<session
  id>.jsonl`, and `~/.claude/hooks/prompt-log.sh print` prints the session's prompts numbered and
  quoted for a PR body under its `Model:` line, with `--commit` in the commit form above under both
  heading lines, and with `--from <n>` from prompt n on. It takes the model and effort of each
  prompt from the session's transcript and names each value with the prompts it ran under when
  `/model` or `/effort` changed one. For a forked session it also prints the prompts from before the
  fork, from the log of the session it was forked from, and only when that log is missing counts
  them without printing them. It leaves out reminders, peer session messages and subagent
  hand-backs, and prints an address as `[pasted: an address]`, a pasted block as `[pasted: <n>
  lines]`, a home path with `~` and a password or token value as `[redacted]`. It prints each
  `Reply:` line from the transcript too, the reply cut at 300 characters, with the same masks and
  an address as `[an address]`, and none under the last prompt of the session that runs it. With
  `--commit` it also names on stderr the `Abbreviations:` lines that earlier commits gave for words
  the prompts use, in the repository `-C <repo>` names, by default the working directory's, and in
  `~/Projects/setup`. Then do only what the printout cannot: leave out and redact as the bullets
  around this one say, in a `Reply:` line as in the prompt it answers, and drop the line with a
  prompt left out whole, replace a spawned task's opening prompt, which another session wrote, with
  `[a task another Claude session wrote, left out]`, say what each pasted address or block was, and
  add the answer marks and the abbreviations, each named line among them whose word stays in the
  message and means the same there. When print leaves the heading out, it exits 1 and says why: run
  it again with `--model <id>` and the model id of the session, or with `--effort <level>` and the
  level `get_session` with `self` gives, as the message asks.
- The PR rules on exclusion and redaction apply to commit messages too: leave out meta prompts,
  and in public and upstream repositories redact downstream project, client and customer names
  with square brackets. The one exception is the public configuration repository, where prompts
  about `~/.claude/CLAUDE.md` or about Claude Code settings are the prompts behind the change and
  stay in. There, and in every directory `sync.sh` mirrors into, internal or not, a quoted prompt
  keeps only the part about the rules or the settings; the rest becomes a bracketed note such as
  `[an ask about a downstream project left out]`, and what stays is redacted as for upstream
  PRs, a content type's name in the project's language included, since it names the project
  as surely as the project's name does.
- A word the user is bound to keep confidential, such as the name of an unreleased product, stays
  out of every commit message, PR body and file of prompts, in a private repository too, its
  `Abbreviations:` line included. Such words stand one per line in the private
  `~/.claude/setup-lists/confidential.txt`: the print gives each as
  `[a confidential detail left out]` and names on stderr the prompts that held one. A session that
  reads an agreement or a mail that makes a word confidential adds it to that list in the same
  turn.
- A repository with a `PROMPTS.md` at its root keeps it current in every commit: write the commit
  message to a file, run `~/.claude/hooks/prompts-md.sh --message <file>` in the checkout, and
  commit the rebuilt file with the change, with `git commit -F <file>`. The script writes the
  file from the prompts sections of the commit messages, newest first, each with its commit and
  PR, so it is never edited by hand. Each rebuild rewrites the whole file and fills in a hash or
  PR that an earlier commit could not name yet, so no commit is amended, force-pushed or added
  only to update the file. On a branch that merges through a PR, the script puts the file back as
  the default branch had it where the two last met, during a merge as well, so no open PR changes
  it and no two conflict over it; the next commit made on the default branch itself rebuilds it
  with the PRs merged since. A conflict in it is settled by running the script again. A
  repository without the file gets one only when the user asks, and before adding it to one that
  merges through PRs, tell the user that it shows a merged PR's prompts only once a commit is
  made on the default branch itself. In the public configuration repository `sync.sh` runs the
  script itself.
