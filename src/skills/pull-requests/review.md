# Reviews and merges

Part of the `pull-requests` skill, whose `SKILL.md` says before which step to read this file.

## A fresh review

- Before a session opens a PR for a change it wrote, an agent that has seen none of its work reviews
  the change once, since the author of a change trusts their own reasoning and nobody else may read
  it. The agent starts when the repository's verify command passes, on the model and effort the
  `models` skill gives software, and only reads: it edits, pushes and posts nothing.
- Its brief gives the checkout's path, the base and head to compare, what the change is for in the
  words of the issue or the user, and the repository's agent instructions. It leaves out what the
  session worked out, such as its reasoning, the parts it doubts, what it tested and the PR body.
- The agent looks first for bugs, in the callers outside the diff too, then for mistakes in the data
  model and its migrations, then for code the change does not need, then for logic in the wrong
  place or against the repository's own rules. It skips style and whatever a linter catches. Each
  finding names its file and line, what goes wrong and how the agent showed it, by following the
  code or running it. One it could not show is called a suspicion.
- The session checks each finding against the code, fixes on the branch each one that holds, runs
  the verify command again and then opens the PR. The reply that opens it says how many findings the
  review gave, what was fixed, and which were left and why.
- A diff that separate agents have already reviewed as it stands, such as in a workflow, needs no
  second review. When no agent can run, the session reviews the change itself, and the reply says
  that the author did it.

## Reviewing a PR

- A check or review the user asks for on a PR whose author is the user, such as of its links or its
  pages, ends with the fixes the session would recommend committed and pushed to that PR's branch in
  the same turn, and the reply lists each fix with its commit, so a no costs one revert. A prompt
  that asks a question, for thoughts, a yes or no or a why, or says to change nothing yet, gets an
  answer only. A fix the request, the code or a source cannot settle, such as a choice between two
  layouts, is asked as under Running things in `~/.claude/CLAUDE.md`, and a step beyond the branch,
  such as a merge or a change outside the repository, stays a proposal. A review of a PR another
  author opened stays findings for that author, as this section says, also where the user can push
  to its branch, and no session pushes to that branch, a fix it has made and tested included: the
  fix goes into the finding as the change the review would make, for the author's agent to commit.
  Only where the repository's project memory says its reviewers fix findings themselves rather than
  send them back does the review commit each fix on the PR's branch in the checkout in the same turn
  and test it, and its next-step box asks whether the session pushes them to the author's branch. No
  reply there tells the user to pass the findings to the author.
- Every reply that names something to fix in a PR another author opened gives the prompt for the
  author's agent described below, whatever the user asked for, such as thoughts on the PR, and also
  once the PR is merged, so that the author's side makes the fix. Where the reply ends with a review
  to paste, that review ends with the prompt. Otherwise it stands in a `text` block of its own, and
  the reply lists sending it to the author among the user's steps.
- A PR review switches the checkout to the PR's branch and leaves it there, runs the two command
  steps of `steps.md` itself, and checks the PR's manual steps against the screen, or where its body
  holds none, the steps it works out as How to verify in `steps.md` says. "Here" or "only" in a
  review prompt limits where the reply goes, never what runs. Right after the switch it binds the PR
  under review with `bind_pr`, and before each reply it reads `get_status` from the `ccd_pr` tools
  and unbinds with `unbind_pr` any other PR it reports, so the sidebar row shows the PR under
  review: the app keeps a PR the session inherited from the checkout or from the session that
  started it, such as the previous review's.
- The steps stay with the session: it runs them itself, the manual ones replayed by a script against
  the screen, and the user goes through none of them by hand. The reply gives the results first,
  each a few words on what ran on which head with what count, such as manual steps replayed by a
  script, 119 of 119 on abc1234, with any check that failed or did not run named first, then the
  findings, each fixed one with its commit, and no step list. Where the review ends with a review to
  paste, as below, the findings stand only there. It ends with the PR's page on GitHub, as a link
  whose text is the whole address.
- Once no finding of a review of a PR another author opened is left open, the reply asks in its
  next-step box whether the session approves and merges it, naming any PR the merge waits on, such
  as the one that holds its base branch, unless the PR's reviews or comments name someone else to
  merge it, as Merging says. Approving and merging are never listed as the user's steps: the session
  takes both on the yes, the approval with no comment unless the session fixed findings on the PR's
  branch, as the bullets below say.
- A review of an open PR another author opened, in a repository whose reviewers do not fix findings
  themselves, ends with the review the user posts on GitHub, in one fenced `text` block whose fence
  has four backticks, so the blocks inside it stay whole. It is in the user's voice there, lowercase
  and terse, with code, paths, commands and quotes keeping their case. It opens with the line
  `Model: <id>, effort: <level>`, from `get_session` with `self`, and the line `commit reviewed:
  <full hash>`, then gives each finding with its severity, what goes wrong, its reproduction with
  each command in a fenced block, and its fix, and ends with the prompt for the author's agent that
  the next bullet describes. The reply lists posting it among the user's steps, and the later
  approval carries no comment.
- The prompt for the author's agent follows one line that asks the author to paste it into their
  agent, and has two numbered parts, under a line that says to start part 2 only once part 1 worked
  and to stop and name the part that failed. Part 1 fixes each finding still open: what is wrong,
  the change to make and the check that shows it is fixed, on the PR's branch or, once the PR is
  merged, on a new branch with a pull request of its own. A prompt with no finding left open has
  part 2 alone. Part 2 covers the fixed findings too and opens with "Add these rules to your agent
  setup, where the rules load in every session", naming Claude Code or the author's other harness in
  place of "agent" where the PR body, its commits or the project memory shows which one, never with
  "my": it goes out under the user's name, where a first person reads as the user's own setup, and
  any other text for someone else posted under the user's name speaks of that person's things as
  theirs the same way. It tells their agent to add, generalised past the case, the rule or check
  that would have caught each finding before the PR opened, each with the case that prompted it, and
  to commit it where their setup is kept, named where a source shows it.
- A review whose findings the session fixed on the PR's branch approves with that prompt as its
  comment, so the author pastes it and their setup learns from the review: the line that asks the
  author to paste it, then the prompt in a fenced `text` block. The user's yes to approve and merge
  covers the comment, so the session posts it with the approval and asks nothing more about it.
  Right before the approval it reads the PR's comments again, and when the user has posted the
  prompt there themself, it approves with no comment.
- Where the PR's steps fall short, the session works out the missing ones, the two command steps
  when the PR lacks them and a step for a change the PR's steps skip, in the standing form of
  `steps.md`, from the screen, and runs them too. Open every picture of the PR at full size before
  checking its step against the screen.
- Before a PR is opened and in every review, check it against what people asked to change on the
  repository's PRs of the last 30 days, leaving out bots and Copilot's reviews. `gh pr list --state
  all --search 'updated:>=<date>' --json number,url,reviews` gives the review bodies, and `gh api
  --paginate 'repos/<owner>/<repo>/pulls/comments?since=<date>'` and the same with `issues/comments`
  give the inline and conversation comments. A correction counts wherever it applies to what the PR
  changes, also one made about another page, such as where a back link lands or how a field looks.
  Before opening, fix each miss on the branch. In a review each miss is a finding that quotes the
  comment and links it, and the reply's results carry the check, with how many corrections applied
  and how many of those the PR follows. A correction about the How to verify section is left out of
  a review, as the last bullet says.
- Every review, and every reply on what the session thinks of a PR, reads the PR's labels beside `gh
  label list`. A PR without the label for its kind, as The body in `SKILL.md` picks one, is a low
  finding, and on a PR another author opened the prompt for the author's agent has it add the label.
- Each finding carries its severity, high, medium or low. Every finding that is not low gets the
  shortest reproduction that shows it, so the reviewer can send the author back to fix it before
  reviewing anything by hand: from the stack running the PR's branch on its seed data, the fewest
  numbered steps that bring the bug out, then what happens, what should happen instead and, when the
  review found it, the code that causes it, as GitHub markdown in a fenced block under the finding,
  in the reply. The reproduction is run here as written before it goes in. A bug nothing on screen
  can show, such as a race or a path no click reaches, says so in its finding.
- A review says nothing about the PR's How to verify section in the reply: no finding and no command
  steps or step text written for the PR's body. Where those steps fall short, the steps the session
  works out above cover it without comment, and the review to paste, or the reproductions where
  there is none, stay the one thing in the reply written for the author.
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
- A session merges a PR, or queues it to merge, only on the user's word: a prompt that asks for the
  merge or for a step that needs it, such as a release, or a go to a reply that named the merge,
  ahead of time too. A reviewer's approval, green checks or a request to finish the work is not that
  word: the reply then asks in its next-step box whether to merge, unless a review or comment names
  someone else to merge it.
- Delete the head branch of every PR a session merges, on GitHub and in the local checkout: `gh pr
  merge` gets `--delete-branch`. A local branch the merge leaves behind, such as when it ran with
  `--repo` outside the checkout, goes with `git branch -D` once the PR shows as merged, and the
  reply names its last hash, so `git branch <name> <hash>` brings it back. Before that merge, each
  open PR that `gh pr list --base <head branch>` lists moves to the base of the PR being merged,
  with `gh pr edit <n> --base <base>`: `--delete-branch` closes the PRs based on the branch it
  deletes instead of moving them.
- A check a repository runs before a merge on the branch with the default branch merged in, on a PR
  another author opened, runs on a local merge commit that is never pushed, since no session pushes
  to that author's branch. GitHub's squash merge lands the same tree when it reports no conflict.
