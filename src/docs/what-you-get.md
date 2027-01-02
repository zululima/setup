# What you get

## Words you will see

- **Repository** (repo): a project folder that git keeps the history of, usually also on GitHub.
- **Commit**: a saved snapshot of changes, with a message saying what changed.
- **Pull request** (PR): asking for your changes to be added to the main version, so others can
  review them first.
- **Hook**: a small script Claude Code runs by itself at a set moment, such as before every command.
  A hook can stop a command before it runs. You never start one yourself.
- **Skill**: written instructions Claude Code reads only when a task needs them.
- **Eval**: a check that runs the same way every time and gives a score, so a change that makes
  things worse shows up.
- **Terminal**: the app where you type commands. On a Mac it is called Terminal.

## Stops mistakes

- [`check-not-piped.sh`](../hooks/check-not-piped.sh): stops Claude from reporting failed tests as
  passed, which happens when the test output goes through another command.
- [`no-github-posts.sh`](../hooks/no-github-posts.sh): switched off, since `settings.json` has no
  entry for it. Added there as a `PreToolUse` hook on Bash, it stops Claude from posting comments or
  reviews on GitHub, where they would appear under your name, unless you typed every word of one in
  a prompt, or it is an approval with no comment.
- [`one-draft-pr-per-repo.sh`](../hooks/one-draft-pr-per-repo.sh): stops Claude from opening a
  second draft PR in a repository where you already have one open, unless you asked to start a new
  issue, so a side change joins that PR.
- [`no-home-search.sh`](../hooks/no-home-search.sh): stops searches of your whole disk, which make
  the Mac ask you for permission folder after folder. On other systems it lets them through.
- [`no-own-chrome.sh`](../hooks/no-own-chrome.sh): stops Claude from starting a Chrome of its own,
  headless or with another profile, to turn a page into a PDF or an image, and sends it to Claude in
  Chrome in your own browser instead.
- [`no-tab-during-call.sh`](../hooks/no-tab-during-call.sh): on a Mac, stops Claude from opening,
  loading or closing a tab in Chrome while you are in a call there, such as Google Meet, so no tab
  takes the call's place on your screen.
- [`feed-reader-guard.sh`](../hooks/feed-reader-guard.sh): lets the agent that reads your LinkedIn
  feed for `/dream` load the feed, scroll and look, and stops every click, key press, other address
  and other command, whatever a post there says. It runs for that agent alone.
- [`no-slack-app-jump.sh`](../hooks/no-slack-app-jump.sh): stops Claude from loading a Slack message
  link in Chrome, which would switch your Slack app to that channel, and gives it the address that
  opens the message in the browser tab alone.
- [`cd-fall-through.sh`](../hooks/cd-fall-through.sh): stops a command from carrying on in the wrong
  folder when moving to the right one failed.
- [`no-foreground-ci-wait.sh`](../hooks/no-foreground-ci-wait.sh): stops Claude from holding its
  turn on a CI run, in the foreground, in a polling loop or in a Monitor, and sends it to the one
  background `gh run watch` per run, which wakes it when the run ends. It also stops a background
  watch with another command after it, which would report a failed run as passed.
- [`no-slow-binary-grep.sh`](../hooks/no-slow-binary-grep.sh): stops a search inside a large program
  file, such as Claude Code itself, that would run for minutes, and shows Claude a way that takes
  under a second. It also stops a `grep` for a word with a counted stretch of text on each side of
  it, which the `grep` of Claude's Bash tool gives up on with no match, and names `rg -o` instead.
- [`zsh-colon-modifier.sh`](../hooks/zsh-colon-modifier.sh): stops a command that puts a colon right
  after an unbraced variable, as in `$ref:src/app.php`, where the Bash tool runs zsh, which reads
  the colon and the letter after it as a modifier, and shows the braced form.
- [`dream-sim-gate.sh`](../hooks/dream-sim-gate.sh): runs the dream simulation in
  [`test/dream-sim`](../test/dream-sim/) on a copy of `dream.js` that Claude starts by its path, and
  stops the run while one of its checks fails, with each failing check. A run started by the name
  dream, as the timers start it, goes through. `sync.sh --commit` holds back a commit of
  `workflows/dream.js` or `test/dream-sim/` on the same checks.
- [`no-git-checkout.sh`](../hooks/no-git-checkout.sh): stops Claude from using `git checkout`, which
  can overwrite files by mistake, and names the `git switch` or `git restore` command instead.
- [`commit-message-width.sh`](../hooks/commit-message-width.sh): stops a commit whose message has a
  line over 72 columns, which GitHub and `git log` show unwrapped, and names each such line.
- [`commit-signoff.sh`](../hooks/commit-signoff.sh): stops a commit that leaves out the sign-off its
  repository asks for, such as a Developer Certificate of Origin check, or adds one that nobody
  asked for.
- [`comment-density.sh`](../hooks/comment-density.sh): after Claude commits in a repository others
  commit to as well, it names each code file whose new lines hold comments at three times the share
  of that file before, or of the files beside a new one, so Claude cuts them to what the code cannot
  say before anyone reviews it.
- [`no-identity-override.sh`](../hooks/no-identity-override.sh): stops Claude from making up a git
  author, even in a throwaway test repository or container, and asks you before it changes the name
  or address your commits carry.
- [`no-own-email-in-requests.sh`](../hooks/no-own-email-in-requests.sh): stops Claude from sending
  your own email address to a website, in a User-Agent, a From header, a mailto contact, a link or a
  web search, also from a script it writes. It reads your addresses from your Claude account, your
  git settings and `~/.claude/own-addresses.txt`, so they are never written in the hook. It also
  stops your name in a User-Agent or a From header, read from your git settings and
  `~/.claude/own-names.txt`.
- [`no-secrets-in-commands.sh`](../hooks/no-secrets-in-commands.sh): stops Claude from typing a
  password, token or key into a command, where "Yes, and don't ask again" would save it in the
  project's `.claude/settings.local.json` and the transcript would keep it. Claude reads the value
  from a file, the keychain or a variable instead. Local defaults such as `root`, and passwords for
  a local database or a container, still go through.
- [`calendar-free-busy-only.sh`](../hooks/calendar-free-busy-only.sh): stops Claude from reading
  other people's calendar events. It can still see when they are free.
- [`slack-user-search-own-workspace.sh`](../hooks/slack-user-search-own-workspace.sh): tells Claude
  that the Slack user search misses members of other companies who write in a shared channel, so it
  reads that channel instead of saying it cannot see their message.
- [`stop-running-stack.sh`](../hooks/stop-running-stack.sh): makes Claude stop the Docker containers
  it started before it finishes, so nothing keeps running and eating battery.
- [`stop-unreachable-claim.sh`](../hooks/stop-unreachable-claim.sh): sends Claude back to try Claude
  in Chrome, where you are signed in, before it says a page or file is out of reach.
- [`stop-log.sh`](../hooks/stop-log.sh): keeps a private log of each time a rule stopped Claude from
  doing what you asked, and says whose rule it was: Anthropic's, a website's, your own, someone
  else's or Claude's own judgement. It notes by itself the steps that auto mode and other built-in
  checks blocked, and sends Claude back once when a reply says it won't do something and nothing was
  logged. Run it without arguments to read the last 30 days. It only records.
- [`verify-gate.sh`](../hooks/verify-gate.sh): sends Claude back to fix its change when the
  repository's verify command fails at the end of a turn, so "done" means the checks passed. It
  reads the command from `git config claude.verify`, a `verify` script in `package.json` or a
  `verify` target in the `Makefile`, runs it only after Claude changed files there, and gives up
  after three tries, when Claude ends the turn again without a change, or when a later turn fails
  with the same errors. When the command cannot run in that checkout, such as for a tool whose
  package is not installed there, it tells you instead. Before it runs the command, it checks
  whether Claude weakened the check instead of fixing the code: a changed verify script or a script
  it runs, a changed test, lint or type checker config, a deleted test file, fewer tests, a changed
  assertion, an added skip, `.only` or suppression comment, or a rewritten snapshot, counting what
  Claude wrote and leaving out what a merge or a branch switch brought in. It sends the turn back
  once with the list, so the reply says why each one was needed. The command runs on the Node
  version the repository's `.nvmrc` names, or nvm's default without one, whatever Node comes first
  on Claude Code's own PATH. It waits for the next turn, and says so, while a running container
  bind-mounts the repository, such as a local stack that is starting or that end-to-end tests read,
  since a verify command's code generation can rewrite files under it.
- [`ask-recall.sh`](../hooks/ask-recall.sh): before Claude asks you a fact, such as which phone you
  test on, it searches your earlier prompts, memory notes, meeting notes and background files with
  `skills/recall`, and when one comes close in meaning it sends Claude back once to read it, so you
  are not asked what you already said. It reads the question in the desktop app's next-step box or
  at the end of the closing message, leaves alone go-ahead questions, choices between options or
  with should or shall, questions on what you mean, questions about a step you take and questions
  about what you did that day, such as one naming a clock time, and lets the same question through
  the second time.
- [`models-reread.sh`](../hooks/models-reread.sh): before Claude asks in the desktop app's next-step
  box which model and effort to start work on, it checks that the turn has read the `models` skill's
  `limits.md`, and otherwise sends Claude back to read it. A copy of the skill loaded earlier in the
  session, or kept by a compaction, can be older than the file, which decides the picks and which
  one the first button takes.
- [`models-current.sh`](../hooks/models-current.sh): when the `models` skill loads, it compares the
  model versions the session's system prompt lists with those the skill's files mention. For one
  newer than those, such as a model that came out the day before, it tells Claude to read the launch
  page before it says which model is best or offers work on one, and to bring the skill up to date.
- [`skills-lost.sh`](../hooks/skills-lost.sh): when Claude Code compacts a long session, it gives
  back each skill the session loaded cut to its first 20,000 characters and as it stood when it
  loaded, and leaves out one loaded since the compaction before if the session restarted in between.
  Some builds then tell Claude which skills to load again, and give those back in the old text too.
  This tells Claude which skills have changed since, so it loads them again or reads the file, and
  for the others which sections it lost and the line to read them from, or that it has to load the
  skill again, before a step they cover.
- [`context-floor.sh`](../hooks/context-floor.sh): a chat used for a long time can be nearly full
  again right after Claude Code compacts it, so it compacts every few steps and uses up the plan's
  limits. At the third compaction within an hour, this has Claude finish the part in hand, write
  down where the work stands and ask whether to go on in a new session.
- [`stack-held-by-peer.sh`](../hooks/stack-held-by-peer.sh): stops one Claude window from stopping
  Docker containers that another window is using.
- [`sessions-idle-wait.sh`](../hooks/sessions-idle-wait.sh): waits until the Claude desktop sessions
  that are working, and on Linux the to-do sessions in tmux, have ended their turns, so Claude asks
  you to restart or quit the app only then, instead of asking you whether they have finished.
- [`honeytokens.sh`](../hooks/honeytokens.sh): stops a session or subagent that reads a fake secret,
  after Anthropic's [honeytokens](https://www.anthropic.com/research/honeytokens). Run it once with
  `plant` to put a fake AWS key, SSH key and GitHub token where no task reads, each around a random
  token kept in `~/.config/honeytokens`. When a tool result holds one, it blanks the token, stops
  the session, logs the trip and plants new tokens. It skips a path where a real file stands, and
  `status` names the planted files and the last trips.

## Keeps git tidy

- [`git-fetch-prune.sh`](../hooks/git-fetch-prune.sh): keeps Claude's picture of GitHub up to date,
  in the background, so it does not act on old information.
- [`git-fetch-before-remote-base.sh`](../hooks/git-fetch-before-remote-base.sh): fetches first and
  waits when Claude is about to branch, rebase or reset from the copy on GitHub, or only to read it,
  so it never starts from an old one.
- [`git-prune-gone-branches.sh`](../hooks/git-prune-gone-branches.sh): deletes old branches when no
  work would be lost, and lists the ones it kept.
- [`delete-leftover-branch.sh`](../hooks/delete-leftover-branch.sh): lets Claude delete a branch on
  GitHub whose pull request you opened and is closed or merged, or a branch with no pull request
  whose commits are all yours and already in one of your pull requests, only when no work would be
  lost, and never the default branch, a protected one, a deployment branch or one that pull requests
  go into. One allow rule for it in `settings.json` lets it past auto mode, and
  [`remote-branches.md`](../on-demand/remote-branches.md) sends a plain delete there.
- [`git-submodule-update-after-switch.sh`](../hooks/git-submodule-update-after-switch.sh): keeps
  submodules, repos inside a repo, in step after Claude switches branch.

## Keeps a record

- [`prompt-log.sh`](../hooks/prompt-log.sh): saves every prompt you type, on your computer only, so
  commits and pull requests can quote the prompts behind them, each with a short summary of Claude's
  reply. It leaves out each word you list in `~/.claude/setup-lists/confidential.txt`.
- [`prompts-md.sh`](../hooks/prompts-md.sh): builds a `PROMPTS.md` file that lists those prompts per
  commit, like the one in this repo. A branch for a pull request leaves the file as the main branch
  has it, so two open pull requests never conflict over it. A `PROMPTS.md` you wrote yourself is
  never written over.
- [`prompts-md-current.sh`](../hooks/prompts-md-current.sh): stops a commit once when Claude did not
  rebuild that file for it, in a repository that keeps one.
- [`no-meta-prompts.sh`](../hooks/no-meta-prompts.sh): keeps prompts about Claude's own setup out of
  a project's history.
- [`abbreviations-listed.sh`](../hooks/abbreviations-listed.sh): holds back a commit whose quoted
  prompts use an abbreviation an earlier commit spelled out, such as pr for pull request, until the
  message spells it out too.
- [`usage-log.sh`](../hooks/usage-log.sh): writes down the tokens each turn used, so you can add up
  a week later.
- [`usage-waiting.sh`](../hooks/usage-waiting.sh): notes when a turn ends with a background run
  still going, so the usage mod puts a gear before that session's name. When a turn ends with no run
  left while the tasks pane Claude opened is still shown, it has the mod close the pane.

## Keeps Claude to the rules

- [`CLAUDE.md`](../CLAUDE.md): the rules Claude follows in every project. It names no person or
  company, so you can copy it as it is.
- [`on-demand.sh`](../hooks/on-demand.sh): keeps rules that matter only around one tool, command or
  kind of session out of `CLAUDE.md`, so they cost nothing until they apply. Each file in
  `~/.claude/on-demand/` says in its first lines when it applies, and the hook adds it to the
  session the first time that happens, or holds a tool call once when the rule has to come before
  it. A test run or build sent beside an edit it holds waits too, since it would run on the old
  files. After a compaction it brings back at once the rules that would otherwise send a finished
  reply back or hold a call a second time. The files here:
  [`app-automation.md`](../on-demand/app-automation.md), [`app-code.md`](../on-demand/app-code.md),
  [`apps.md`](../on-demand/apps.md), [`background-runs.md`](../on-demand/background-runs.md),
  [`ci-workflows.md`](../on-demand/ci-workflows.md), [`companies.md`](../on-demand/companies.md),
  [`connector-files.md`](../on-demand/connector-files.md),
  [`connectors.md`](../on-demand/connectors.md), [`cvss.md`](../on-demand/cvss.md),
  [`data-checks.md`](../on-demand/data-checks.md),
  [`device-specs.md`](../on-demand/device-specs.md), [`faults.md`](../on-demand/faults.md),
  [`for-a-friend.md`](../on-demand/for-a-friend.md), [`forms.md`](../on-demand/forms.md),
  [`games.md`](../on-demand/games.md), [`git-ssh.md`](../on-demand/git-ssh.md),
  [`help-articles.md`](../on-demand/help-articles.md),
  [`in-place-edits.md`](../on-demand/in-place-edits.md),
  [`later-costs.md`](../on-demand/later-costs.md),
  [`launch-changes.md`](../on-demand/launch-changes.md),
  [`libreoffice.md`](../on-demand/libreoffice.md),
  [`local-stacks.md`](../on-demand/local-stacks.md),
  [`matching-a-reference.md`](../on-demand/matching-a-reference.md),
  [`meeting-dates.md`](../on-demand/meeting-dates.md),
  [`meeting-facts.md`](../on-demand/meeting-facts.md),
  [`memory-notes.md`](../on-demand/memory-notes.md),
  [`memory-sharing.md`](../on-demand/memory-sharing.md),
  [`missing-box-remote.md`](../on-demand/missing-box-remote.md),
  [`missing-box.md`](../on-demand/missing-box.md), [`new-tools.md`](../on-demand/new-tools.md),
  [`next-step-box.md`](../on-demand/next-step-box.md), [`no-folder.md`](../on-demand/no-folder.md),
  [`notifications.md`](../on-demand/notifications.md),
  [`page-entry.md`](../on-demand/page-entry.md),
  [`phone-screens.md`](../on-demand/phone-screens.md), [`plans.md`](../on-demand/plans.md),
  [`printing-secrets.md`](../on-demand/printing-secrets.md),
  [`process-checks.md`](../on-demand/process-checks.md),
  [`program-options.md`](../on-demand/program-options.md),
  [`programs.md`](../on-demand/programs.md), [`qr-codes.md`](../on-demand/qr-codes.md),
  [`read-aloud.md`](../on-demand/read-aloud.md),
  [`read-before-asking.md`](../on-demand/read-before-asking.md),
  [`rebase-dates.md`](../on-demand/rebase-dates.md),
  [`release-docs.md`](../on-demand/release-docs.md),
  [`remote-branches.md`](../on-demand/remote-branches.md),
  [`removals.md`](../on-demand/removals.md), [`reply-button.md`](../on-demand/reply-button.md),
  [`restarts.md`](../on-demand/restarts.md),
  [`screen-captures.md`](../on-demand/screen-captures.md),
  [`service-output.md`](../on-demand/service-output.md),
  [`session-messages.md`](../on-demand/session-messages.md),
  [`shared-entries.md`](../on-demand/shared-entries.md),
  [`shared-topics.md`](../on-demand/shared-topics.md), [`sign-ins.md`](../on-demand/sign-ins.md),
  [`simulators.md`](../on-demand/simulators.md),
  [`sleep-settings.md`](../on-demand/sleep-settings.md),
  [`staging-links.md`](../on-demand/staging-links.md), [`stop-log.md`](../on-demand/stop-log.md),
  [`submodules.md`](../on-demand/submodules.md),
  [`terminal-tabs.md`](../on-demand/terminal-tabs.md),
  [`training-sets.md`](../on-demand/training-sets.md),
  [`uninstalls.md`](../on-demand/uninstalls.md),
  [`unseen-machines.md`](../on-demand/unseen-machines.md), [`video.md`](../on-demand/video.md) and
  [`visual-checks.md`](../on-demand/visual-checks.md). A rule that needs a fact about you, such as
  your work email for forms, reads it from a file of yours under `~/.claude/about-me/` that it
  names, so the rule itself holds nothing private. These hold for me alone and show the same
  mechanism at work: [`away-mode.md`](../on-demand/away-mode.md) for steps left in Chrome while a
  shut lid puts apps away, [`cachyos-desktop.md`](../on-demand/cachyos-desktop.md) for every session
  on my Linux desktop, [`code-signing.md`](../on-demand/code-signing.md) for the certificate my
  tools are signed with, [`cv-review.md`](../on-demand/cv-review.md) for reviews of a CV, LinkedIn
  and GitHub, [`desktop-jobs.md`](../on-demand/desktop-jobs.md) for jobs the Mac sends to my Linux
  desktop, whose installs wait until I am there, [`desktop-word.md`](../on-demand/desktop-word.md)
  for what "desktop" means in my prompts, [`drafts.md`](../on-demand/drafts.md) for drafts in my
  voice, [`dream-backlog.md`](../on-demand/dream-backlog.md) for the count of dream proposals that
  wait for my answer, [`downloads.md`](../on-demand/downloads.md) for downloads, which run without
  asking and name the network they ran over, [`estimates.md`](../on-demand/estimates.md) for
  estimates of my own work and for how-much questions, which get the total first,
  [`fine-tune-queue.md`](../on-demand/fine-tune-queue.md) for model training run through a queue,
  which the session that queued it waits for as a background task,
  [`finnish-terms.md`](../on-demand/finnish-terms.md), my glossary of Finnish words for terms from
  English and of the terms that keep their English word, with the Finnish words in
  [`finnish-words.md`](../on-demand/finnish-words.md) and its Nostr, MLS and White Noise entries in
  [`finnish-terms-nostr.md`](../on-demand/finnish-terms-nostr.md),
  [`heavy-local-work.md`](../on-demand/heavy-local-work.md) for model work on my Mac, which runs lid
  open or shut and says how much memory and time it takes,
  [`iphone-automations.md`](../on-demand/iphone-automations.md) for the automations on my iPhone and
  the shortcuts they run, [`iphone-cable.md`](../on-demand/iphone-cable.md) for what sessions do on
  my iPhone over the cable, [`iphone-photos.md`](../on-demand/iphone-photos.md) for pictures from
  [my iPhone](iphone.md), [`iphone-shortcuts.md`](../on-demand/iphone-shortcuts.md) for the
  shortcuts and apps sessions build for it,
  [`machine-settings.md`](../on-demand/machine-settings.md) for settings and the Claude app's own
  state on the Mac and the Linux desktop, [`microphone.md`](../on-demand/microphone.md) for my
  microphones, which come on only once I say yes, and for when I want to talk to Claude,
  [`one-liners.md`](../on-demand/one-liners.md) for what I mean by a one-liner,
  [`other-machine.md`](../on-demand/other-machine.md) for the Mac and the Linux desktop that share
  `~/.claude`, [`schedule.md`](../on-demand/schedule.md) for my working hours,
  [`user-away.md`](../on-demand/user-away.md) for the decisions left when I am away or busy, all
  asked at once, and [`whereabouts.md`](../on-demand/whereabouts.md) for where I set out from, which
  a session reads from the Mac's network before it compares routes.
- [`project-memory.sh`](../hooks/project-memory.sh): a session loads the memory of the folder it
  started in alone, so when one started elsewhere first reads, runs a command in or edits a project
  under `~/Projects`, this hook gives it that project's memory index, once per session and again
  after a compaction. A first edit waits until it is read. An edit of a file this repository mirrors
  counts as work on this repository.
- [`drafts-folder-reuse.sh`](../hooks/drafts-folder-reuse.sh): when Claude is about to make a new
  folder in `~/.claude/drafts` or `~/Downloads`, it names the earlier folders there and in the
  archives whose names share a word with it, so a later session of the same work keeps adding to the
  folder it already has.
- [`rules/causes.md`](../rules/causes.md): before Claude names the cause of a change, such as a
  battery drain or an error that started on some day, it compares the same measure at a time without
  the change, tests which of several changes does it, and calls a cause that no log or file shows a
  guess. Claude Code reads every file in `~/.claude/rules/` in each session.
- [`rules/about-me.md`](../rules/about-me.md): how I want answers, with the corrections behind each
  in my own words: the shell of each machine, answers for Finland in metric units, copy-ready
  blocks, tables and numbered sources, and one-liners I can type.
  [`rules/known-abbreviations.md`](../rules/known-abbreviations.md) lists the abbreviations Claude
  may leave unexplained, and [`rules/machine-setups.md`](../rules/machine-setups.md) points to the
  private files about my machines, family and car. My pronouns and the names of people and
  organisations sit in private files beside them.
- [`claude-md-changed.sh`](../hooks/claude-md-changed.sh): tells a running session when the rules,
  or the skill for pull requests, commit messages or models, were changed in another window.
- [`permission-mode-changed.sh`](../hooks/permission-mode-changed.sh): tells a running session when
  you switched its permission mode, so it never names the old one.
- [`prompt-feedback-box.sh`](../hooks/prompt-feedback-box.sh): makes sure every reply to a prompt
  you typed ends with a short note on how your prompt could have been better, and sends Claude back
  when that note says a request could be read two ways and Claude built both, so it asks you
  instead, or that Claude picked something your prompt left open while the rewritten prompt states
  it as yours, or when it owns a mistake and nothing was changed to prevent the next one.
- [`stop-gendered-pronoun.sh`](../hooks/stop-gendered-pronoun.sh): sends Claude back when its reply,
  or the recap or question under it, calls someone he or she outside commands, quotes and links,
  unless you listed that person's pronouns, with where they come from, in
  `~/.claude/rules/pronouns.md`. Everyone else is they.
- [`stop-links-whole.sh`](../hooks/stop-links-whole.sh): sends Claude back when its reply gives a
  web link whose text is not the whole address, or names a pull request or issue by number without
  linking it, other than in the title of a linked session, so you always see where a click leads. It
  also sends back a link to Slack's web client, which stays in the browser, and names the one that
  opens your Slack app.
- [`stop-woken-answer.sh`](../hooks/stop-woken-answer.sh): when another session's message or a
  finished background run wakes Claude right after an answer and Claude ends on a short note, sends
  it back to write that answer again in full under the news, so the last message holds all of it.
- [`stop-prose-lint.sh`](../hooks/stop-prose-lint.sh): sends Claude back when its reply or next-step
  box uses a dash, typographic quote, arrow or ellipsis character, gives a company with its form
  such as Oy, opens a Finnish answer with a yes word such as joo, points to an earlier reply or to
  text above that you do not read, gives you a step with "if you haven't yet" instead of checking
  whether you did it, or ends on a question too long for the next-step box or on one that would
  leave Cmd+Enter without a button: one about committing, or about merging or opening a pull
  request, or an open one such as "What would you like to work on?".
- [`archive-when-done.sh`](../hooks/archive-when-done.sh): when Claude finishes with nothing left to
  ask or do, makes it ask in the next-step box whether to archive the session, in the one wording
  known to give a reply button, with Archive as the first button, or, when it only started another
  session and handed its task to it, archive itself without a closing reply. When a step of yours is
  still left, it makes Claude ask in the next-step box whether it is done, with Done as the first
  button. It asks for that also while a background run with no end time goes on, since such a run
  often waits for you. When all that is left waits for days on someone else, it makes Claude ask for
  your go on the step after that wait, or whether to archive the session. A reply that ends on no
  question goes back on every git branch, one with work under way included. It checks a turn that a
  hook already sent back too, and sends back once more a reply that still ends on no question. A
  session started from another one passes when it only answers `ready` before its task arrives. So
  does a session that runs prompt files in a terminal, where nothing can act on the question.
- [`stop-done-first-button.sh`](../hooks/stop-done-first-button.sh): when Claude's steps for you end
  with a reply to give about something it does next, after steps you carry out by hand, makes the
  next-step box's first button say Done together with its recommended reply, such as "Done, request
  the review", so one Cmd+Enter ends your steps and gives the go.
- [`side-question-no-compact.sh`](../hooks/side-question-no-compact.sh): keeps the question and its
  Cmd+Enter button from going missing under a reply in a long chat. The desktop app waits 10 seconds
  for them, and a chat about to be compacted took longer, so the hook has the question answered
  first and the chat compacted at your next prompt.
- [`missing-box-check.sh`](../hooks/missing-box-check.sh): when you say that the question or its
  Cmd+Enter button was missing under a reply, or just type `x`, checks every known cause in one go,
  such as a prompt or a session you started from another device, a command or message of a mod or a
  question too open for a button, and logs the misses that none of them explains. Claude runs it
  itself.
- [`missing-box-retry.sh`](../hooks/missing-box-retry.sh): brings back the question and its
  Cmd+Enter button when they are missing because the answer behind them came too late. The desktop
  app gives up after 10 seconds, so Claude then writes its reply once more by itself, and the app
  asks again.
- [`away-push-wake.sh`](../hooks/away-push-wake.sh): keeps the question and its Cmd+Enter button
  under a reply whose question went to your phone. The `away-push` mod below used to ask Claude for
  that push with a message of its own, which the desktop app takes for one from another device, and
  with Remote Control on the button then stayed away until you typed there again. Now this hook
  wakes the session with the request instead.
- [`transcript-lines.sh`](../hooks/transcript-lines.sh): gives the other hooks the lines of a chat's
  log that they look at. A long chat's log passes 100 MB, and a check that read all of it was cut
  off at its time limit, so the reply went out unchecked.
- [`detach-started-session.sh`](../hooks/detach-started-session.sh): when Claude starts another
  session, reminds it to move that session to the top of the sidebar instead of under its own, and
  to archive itself right after when handing the task on was all it had left.
- [`no-session-cards.sh`](../hooks/no-session-cards.sh): stops Claude from proposing another
  session as a card you have to click. It asks under its reply instead, with the model and effort
  the session would run on, so one shortcut says yes.
- [`memory-plain-characters.sh`](../hooks/memory-plain-characters.sh): points out long dashes in
  Claude's memory notes, so Claude swaps them for plain punctuation.
- [`claude-md-memory-index.sh`](../hooks/claude-md-memory-index.sh): when Claude changes a rule in
  `CLAUDE.md`, shows it every memory note index, so it fixes the notes that still say the old thing.
- [`readme-one-screen.sh`](../hooks/readme-one-screen.sh): when Claude writes or edits the README of
  a repository of yours and it comes to more than one screen on GitHub, by an estimate from its text
  and pictures, tells Claude, so it shortens the README and measures it in Chrome.
- [`root-rendered-only.sh`](../hooks/root-rendered-only.sh): stops a push that puts a new file or
  folder at the top of a public repository of yours, other than one GitHub renders or reads there,
  such as the README or a licence, so the README shows right under the file list and the rest goes
  into `src/`. Forks and GitHub Pages sites are left alone, and the same push a second time goes
  through. It also stops a first push, or one that changes the licences, when `LICENSE` is not the
  AGPL-3.0 or no `LICENSE-PROSE` holds CC BY-SA 4.0, on a Pages site too.
- [`own-repository.sh`](../hooks/own-repository.sh): stops Claude once when it adds a new tool to a
  repository where you keep several, so it first settles whether the tool belongs in one of its own,
  as anything made for a single game does, and asks you to create that one when it is missing.
- [`share-memories.sh`](../hooks/share-memories.sh): shares Claude's notes about a project with your
  team. It does nothing until you set it up.
- [`sync-conflicts.sh`](../hooks/sync-conflicts.sh): if you keep `~/.claude` the same on two
  computers with Syncthing, tells Claude about each file both changed at once, which Syncthing keeps
  twice, so Claude merges the two back. It does nothing otherwise.
- [`delete-sync-conflict.sh`](../hooks/delete-sync-conflict.sh): lets Claude delete such a copy once
  it is merged, and refuses any other file, so one allow rule for it in `settings.json` lets it past
  auto mode.
- [`run-allowed-bare.sh`](../hooks/run-allowed-bare.sh): when auto mode refuses a command that an
  allow rule in `settings.json` would let through on its own, and what follows it only trims the
  output or checks on git, such as a pipe into `tail`, tells Claude once those calls end to run the
  allowed command alone and the rest in a call of its own.
- [`prompt-inbox.sh`](../hooks/prompt-inbox.sh): if your two computers hand each other Claude Code
  prompts as files in a synced folder, a greeting alone on the Linux one, such as hi, lists the
  prompt files no session there finished, so Claude runs what is left, and calls a run stopped when
  its transcript has logged no turn for 30 minutes, so Claude can look at its pane and take it over.
  The day's first other prompt there gets the same check, and when a file waits, Claude starts a
  session that says hi for you. A later prompt has Claude offer that session, in one session a day
  for each file, and a file that a greeted session took up is left alone while that session runs. On
  the Mac, any prompt you type claims each file waiting for it, so that no second session takes it
  too, and Claude offers to start a session that runs it. Beside each file it lists, it says what
  you typed since in the session that wrote it, and which question each prompt answered, so an idea
  you turned down on one computer is not started on the other. It finds that session in the
  transcripts, so the two computers have to share them. It does nothing otherwise.
- [`fart-report.sh`](../hooks/fart-report.sh): if you run
  [pierumikki](https://github.com/zululima/pierumikki) with its `--keep` option, a prompt that says
  no more than "farted" saves what the microphone on your chair heard in the last 2 minutes, your
  talk included, on your own computer, and tells Claude which file to read. It does nothing
  otherwise.
- [`toggl-month-end.sh`](../hooks/toggl-month-end.sh): on the last day of a month, has Claude check
  your Toggl hours at the first prompt you type and then at every prompt that is work and that no
  entry covers yet, in whatever session, since Toggl can lock the month once it is over. How to
  check them is yours to write, in `~/.claude/skills/toggl/month-end.md`: without that file, or away
  from a Mac, it does nothing.
- [`plan-limits.sh`](../hooks/plan-limits.sh): a status line for Claude Code in a terminal, which
  shows how much of your plan's 5-hour and weekly limits is used, on the plans that report it, and
  keeps those figures in a file. It shows the weekly limit of Fable too, once a desktop session's
  line under the prompt box has put it in that file, since no terminal session can read it. With it
  `/dream` stops before your limits in a terminal session too, where the usage card of the desktop
  app is out of reach. On other plans it shows and writes nothing.
- [`safeguard-flag-suggest.sh`](../hooks/safeguard-flag-suggest.sh): on Opus 5.6, Opus 5.5 or Fable
  5.2, holds the first message of a session that says something like exploit, injection or brute
  force before Claude reads it, since Claude's cyber safeguards can stop a session over it, and
  suggests Sonnet 5.5 or other words. It goes by a list of words, so it also holds harmless
  messages, and it misses a stop that comes from what Claude reads later. It is no privacy tool:
  with Remote Control on, Anthropic's servers store the session's transcript. When the safeguards
  stopped a session, it holds the next message you send there, since the same model would likely
  stop it too, and suggests picking Sonnet 5.5 first for a cyber or cryptanalysis flag, Opus 5.5 for
  a flag on AI research, or a new session that says what the work is for after a flag of another
  category. When that message asks to archive the session, the notice says how to, since a stopped
  session cannot do it. Send a held message again and it goes through.
- [`safeguard-step-ask.sh`](../hooks/safeguard-step-ask.sh): on Opus 5.6, Opus 5.5 or Fable 5.2,
  asks you before Claude reads a private key or certificate, the keychain's secrets, a licence,
  serial-number or DRM check, or a firmware or disk image, which Claude's cyber safeguards can stop
  a session for, and says how to take the step on Sonnet 5.5 instead. Once you let one such read
  run, the session asks no more about that kind.

## Extras

- [`settings.json`](../settings.json): turns the hooks on, picks my model, blocks a few tools,
  leaves "Co-Authored-By: Claude" off commits and keeps old sessions for 90 days instead of 30. It
  stops the shell commands that a skill or custom command can run as it loads, before Claude has
  read it, so one of your own that needs them shows a placeholder in their place. It also turns on
  Anthropic's Theme Examples plugin, 38 animated backdrops behind the chat in the desktop app, which
  show nothing until you pick one with `/custom-theme`. It also starts each of Claude's commands in
  the session's own folder, whatever folder the one before moved to, so none runs in the wrong place
  and, on Linux, the sandbox leaves no empty placeholder folders elsewhere.
- [`mods/session-usage`](../mods/session-usage): a line under the prompt box that shows how much of
  your plan's 5-hour and weekly limits is used and, after an open book, how much of its weekly limit
  of Fable, which only the desktop app's usage card reports, each with a blue circle, which Fable's
  leaves out, a yellow one from 75% or a red one from 90%, and the minutes left of a sign-in in the
  session's Chrome tabs while one lasts. In the desktop app a heading in the sidebar, such as "Week
  97%, Fable 32%", shows the two weekly figures before you start a session too. It is an empty
  section, which the app shares between your computers, so the mod switches on showing empty groups,
  and deleting the section turns it off. Every session's name starts with a penguin on Linux or a
  red apple on macOS, so a list of both machines' sessions in Remote Control tells them apart, then
  a fire and the minutes its cache stays warm (a warm cache makes the next message cheaper), or an
  ice cube and the hours since you last used it once it is cold, so a sidebar sorted by name lists
  the last used first among those, or a gear while it waits on a background run or on a job it added
  to a queue that marks it in `usage-queued`, never on a session it started. A session you start
  from your phone over Remote Control gets a phone before the penguin or apple. A session waiting on
  a run opens its tasks pane when you open it, then closes the pane the next time you open it after
  the run is done. The Terminal pane opens beside every session, new or old, the first time you look
  at it, and stays closed once you close it. On a Mac the Terminal goes under your other side panes,
  such as the tasks pane or a simulator, so you see both: the mod drags its tab there when the first
  of them opens and you have left the mouse and keyboard alone for 2 seconds, and takes the pointer
  for about a second. Type `/switch opus xhigh` in any session, even while it works, and it moves to
  that model and effort once the turn ends, or ask Claude to switch another session, on either of
  your machines, which takes effect at that session's next message without waking it. Turn
  `ultracode` on or off in `settings.json` and every open session follows within seconds of being
  idle, where Claude Code alone reads it only as a session starts. The tokens and what they would
  cost show once a week instead, in the report of the last `/dream` run before the weekly reset.
- [`mods/archive-files`](../mods/archive-files): when you archive a session in the desktop app, the
  files it made for you move within seconds, on macOS and on Linux: its drafts folder to
  `~/.claude/archive/`, and its folder in `~/Downloads`, the finished work, to `~/Archive/`, where
  Finder and your file manager show it. Memory notes, handoff notes, background files and prompt
  files still waiting for your other machine that named them point to where they went. Unarchive the
  session and the files it changed move back to where they were, with the notes pointing there
  again. A folder stays when the archived session only read it, or when another open session uses
  it, on your other computer too, and moves later once that session is archived. For that, each
  computer writes a list of its own sessions, ids and open or archived alone, to
  `~/.claude/machine-sync/app-sessions/`, which has to sync between them. On a Mac it also closes
  every Chrome tab that no open session uses, the archived session's and your own, such as a page
  you signed in on, through Chrome's AppleScript, so macOS asks once whether Claude may control
  Google Chrome. When no tab would stay, the last one stays open at a blank page, so Claude in
  Chrome keeps the window it connects through. Before the close, a small companion extension of
  yours in Chrome takes those tabs out of their tab groups, which makes Chrome delete each saved
  group rather than pin it to the bookmarks bar. Groups that were already closed, by a window
  closing or Chrome quitting, it reopens from their chip on a New Tab page that the extension opens,
  then ungroups and closes, only while every Chrome window is behind another app and no call is on
  in Chrome. It looks after an archive and about once an hour, and takes each closed group that
  bears the mark of Claude in Chrome or a session's title, an open session's too, since no session
  gets its group back. Nothing it does shows Chrome, brings it to the front or types into it, and if
  Chrome ever comes forward, the sweep turns itself off. It reads the app's own list of archived
  sessions, which is not documented and may change in an update. If files stop moving,
  `~/Library/Logs/claude-archive-files.log` on a Mac, or `~/.local/state/claude-archive-files.log`
  on Linux, shows the last time it worked.
- [`mods/away-push`](../mods/away-push): when sessions wait for your answer and you have left all
  your machines, your phone gets one push for all of them, once you have typed to no session for 5
  minutes. A single question comes with its session's title, several as a count and the titles. The
  next push waits until you have typed or been at a machine again, so a question asked in between
  stays quiet until then, unless the file `work-mode` in that folder holds `on`: then the questions
  that came since get a push too, 10 minutes after the last one at the earliest. `shot-relay` below
  fills that file from the iPhone. The sessions keep their questions in `~/Misc/.claude-away-push`,
  which has to sync between your machines for one push to cover them all. The mod has Claude send
  the push, since one a mod sends itself never reaches the phone, which shows as a second turn that
  gives the reply again. The hook `away-push-wake.sh` above starts that turn, and without it the mod
  does so itself after 15 seconds. A question you stay at a machine with for 25 minutes, one about
  archiving the session and a turn that ends with no question send nothing. Claude Code's own
  setting pushes only permission prompts and question cards, not a question in the text. The mod
  goes by the file that `presence` below keeps, and `/tmp/claude-away-push.log` shows each request
  and push with Claude Code's answer.
- [`mods/theme-everywhere`](../mods/theme-everywhere): the theme you pick with `/custom-theme` shows
  in every session on that computer, not only in the project you picked it in. The Theme Examples
  plugin keeps one pick per project folder, so a session with no folder would never see it. This
  makes the plugin store one pick for all of them, so its "this project" now means every project. A
  theme picked for one session alone still covers only that session. If an update of the plugin
  renames what it stores, picks go back to one per project.
- [`mods/theme-by-charge`](../mods/theme-by-charge): on a Mac on its charger, at any battery level,
  every session in the desktop app gets a moving dark backdrop, the heaviest the Mac has room for.
  With the other apps under 25% busy that is Deep Water, Aurora or Ember, then Vector Range, Dither
  Dunes Night, and Departure Board or Braille Stars as they use more, and none from 90% or on
  battery. Themes that share a level take turns of 30 minutes. It looks every 30 seconds, goes
  lighter at once and heavier only after five calm minutes. A Linux PC with an NVIDIA card gets one
  by load alone, and a Linux laptop or a machine with another card gets none. A theme you pick with
  `/custom-theme` stays until you clear it. The limits come from measuring each theme on an M5
  MacBook Air, so another machine may want others, which stand in `theme.sh`. The scenes are copied
  unchanged from the Theme Examples plugin 0.6.0, under the Apache License 2.0 beside them.
- [`mods/whole-links`](../mods/whole-links): gives each web link in a reply its whole address as its
  text before the reply is saved, so "the guide" with a link behind it becomes the guide and then
  its address. `stop-links-whole.sh` above then has no link text to send back, which would have
  Claude write the whole reply again. Code, pictures and numbered source links such as [1] stay as
  written. The text is changed only once the reply is complete, so while Claude still writes it you
  can see the old link. A pull request or issue named with no link is left to that hook.
- [`archive-banners`](../archive-banners/install.sh): the Claude desktop app shows a "Claude
  archived" banner each time Claude archives a session that no window shows, and a "Claude moved to
  top level" banner each time it moves such a session out from under the one that started it. None
  of its settings turns those off. On Linux with KDE Plasma,
  [`close-archive-banners.sh`](../archive-banners/close-archive-banners.sh) watches the session bus
  and closes each such banner about 10 ms after Plasma gets it. On a Mac,
  [`close-archive-banners.swift`](../archive-banners/close-archive-banners.swift) watches
  Notification Center and closed test banners in about 0.3 seconds, so a banner may flash, and a
  sound it comes with still plays. The Mac one needs the same Accessibility permission as
  `dock-gap`, for the whole Mac: System Settings on macOS 27.3 also lets you choose Notification
  Center alone, but macOS then refuses the closer's requests and no banner closes. Until its Live
  Activity switch there is off, macOS shows a blue pill in the menu bar each time it reads a banner.
  It takes an optional `signing-identity` file as `dock-gap` does, and logs each close to
  `~/Library/Logs/close-archive-banners.log`. Claude's other notifications stay. A closed banner
  also leaves the notification history, and an app update that renames a title stops the closer for
  that banner with no warning. This starts it at every login, as a systemd user service on Linux and
  a LaunchAgent on a Mac:
  ```bash
  ~/.claude/archive-banners/install.sh
  ```
- [`presence`](../presence/install.sh): my phone gets Claude's pushes, such as a question waiting
  for an answer, only once I have left every computer: each is locked, asleep or off, has its
  displays off, or was left on: on a Mac with no touch for 20 minutes, on Linux while I went out.
  [`lock-listener.swift`](../presence/lock-listener.swift) on a Mac and
  [`lock-listener-kde.sh`](../presence/lock-listener-kde.sh) on Linux with KDE Plasma keep
  `/tmp/claude-present-here` in step with the screen: it is there while the screen is unlocked, and
  on KDE also a display is on. [`share-presence.sh`](../presence/share-presence.sh) writes that to
  the synced folder `~/Misc/.claude-presence`, reads what the other computers wrote there, and keeps
  the file that `CLAUDE_CLIENT_PRESENCE_FILE` in `settings.json` names while I am at any of them.
  Claude Code skips the push then. A computer that has written nothing for 10 minutes counts as
  left. The desktop app pushes a session that no window shows even while you work in another one, so
  [`push-only-when-locked.sh`](../hooks/push-only-when-locked.sh) stops Claude's own pushes while
  the file is there. On Linux the listener also leaves the file out while
  `~/.local/state/claude-presence/away` was touched in the last 3 minutes, which a program that
  knows you have left keeps fresh: on my desktop the watcher behind the light strip in
  [Linux](linux.md), once my iPhone has been off the home Wi-Fi for 10 minutes. This starts both at
  every login, as LaunchAgents on a Mac and systemd user services on Linux:
  ```zsh
  ~/.claude/presence/install.sh
  ```
- [`energy`](../energy/install.sh): which Claude Code sessions and prompts used the battery. macOS's
  own battery log puts every session, and every command a session runs, under the Claude app.
  [`energy-sampler.swift`](../energy/energy-sampler.swift) reads each process's energy every 10
  seconds while the Mac runs on battery and groups it by session, as the files Claude Code keeps in
  `~/.claude/sessions` name each session's process. It also reads the chip's own energy counters
  through IOReport, without root: CPU, GPU, Neural Engine, memory and display engine.
  [`report.py`](../energy/report.py) ranks sessions and prompts by joules, against what the
  battery's charge counter says it gave, prices commands too short to see running from the chip's
  CPU energy, shares out the GPU by each app's GPU time and gives root processes, the memory and the
  screen with the rest of the Mac rows of their own. The dream run's battery check reads it. Mac
  only. This builds the sampler and starts it at every login:
  ```zsh
  ~/.claude/energy/install.sh
  ```
- [`security-news`](../security-news/install.sh): security news for the software you maintain, at
  the first prompt you type after it comes out. You tell Claude what you maintain and where it runs,
  and the [`security-news` skill](../skills/security-news/SKILL.md) has it keep that as a list on
  your computer, `~/.claude/security-news/watch.json`, which no repository gets. The Rust program in
  [`security-news/src`](../security-news/src/main.rs), whose libraries
  [`Cargo.toml`](../security-news/Cargo.toml) names and [`Cargo.lock`](../security-news/Cargo.lock)
  pins, reads the versions each entry runs from the Dockerfiles and lock files of its checkout, as
  the remote has the branch, and compares them with the security pages of Node, PHP, Rust, nginx,
  Tailscale, MySQL and Amazon's Aurora MySQL, the public [CVE](https://nvd.nist.gov) records of
  RustDesk and Syncthing, the advisories of any GitHub repository the list names and, for npm,
  Composer, Cargo and Swift packages, the [OSV](https://osv.dev) database. It downloads OSV whole
  rather than asking it about your packages, so no package name leaves the computer. Software
  without a feed here, such as Redis, gets the Hacker News stories of 20 points or more that name it
  beside a security word. [`security-news.sh`](../hooks/security-news.sh) builds the program when
  its source has changed, and as a `UserPromptSubmit` hook hands each hole that affects a version
  you run, once per computer, to the next prompt you type, with its fixed version and the service
  that has it. It tells Claude to name it after its answer whatever the prompt is about, and to end
  on the question whether Claude fixes it, the yes first, also in packages only development uses. On
  the yes Claude makes the fix in a new session, so the one you were in stays on its subject. When
  the work has a question of its own to ask, `security-news.sh --later` puts the hole away for an
  hour. A hole with no fixed version comes again once there is one. A task notification, a message
  from another session and an opening prompt another session wrote get nothing, and holes already
  over 7 days old at an entry's first check come as one line of counts. `security-news.sh` alone
  prints the list, what is checked and every open hole, and with a date, as `security-news.sh
  <YYYY-MM-DD>`, what came out since. It needs Rust 1.88 or newer. This checks every 15 minutes, as
  a LaunchAgent on a Mac and a systemd user timer on Linux, and without it the hook checks in the
  background once the last check is over 30 minutes old:
  ```zsh
  ~/.claude/security-news/install.sh
  ```
- [`work-awake.sh`](../hooks/work-awake.sh): keeps a Mac's display on while Claude works, so you can
  close the lid without the screen locking. With sleep turned off (`sudo pmset -a disablesleep 1`) a
  Mac keeps running with the lid shut, but macOS locks the screen as the display turns off, and a
  locked screen keeps Claude's clicks and screenshots from reaching your apps. The hook marks each
  session as working from your prompt until it finishes, holds the display on with `caffeinate`
  while any is, and lets go about 40 seconds after the last one finishes, or once no marked session
  or its agents have had a prompt, an answer or a tool result for 15 minutes, such as while Claude
  waits for you, since a display held on with the lid shut uses more battery. It does nothing while
  sleep is on. Mac only.
- [`login-path.sh`](../hooks/login-path.sh): the desktop app starts Claude Code with the `PATH` of
  your login shell, and when reading it fails it falls back to a fixed list of folders, which leaves
  out what your `~/.zshrc` adds and puts the oldest nvm Node first, so a tool such as a project's
  CLI is not found. At the start of a session with that list, the hook reads the `PATH` of a login
  shell and hands it to the session's Bash commands through the env file Claude Code gives
  `SessionStart` hooks, and tells Claude when even the login shell gives none. Mac only.
- [`lid-sleep`](../lid-sleep/lid-sleep.sh): for a Mac with sleep turned off. A LaunchAgent runs it
  every 60 seconds: with the lid shut and no external display it turns the display off, unless
  `display-black` below holds it on for the hotspot, and while `work-awake.sh` holds the display on
  for a working session, or my hotspot watcher runs, it leaves the display on, its backlight held
  down by `display-black` below, and removes this Mac's own marker, `/tmp/claude-present-here` of
  `presence` above, so the Mac counts as left. It logs to `~/Library/Logs/lid-sleep.log`. Mac only,
  with no installer yet.
- [`display-black`](../lid-sleep/display-black.swift): keeps each external screen listed in
  [`black-screens`](../lid-sleep/black-screens) black while the lid is shut, for a desk where the
  Mac works on with its lid shut and nobody watches that screen. A LaunchAgent with KeepAlive runs
  `display-black watch` on that file. The moment the lid shuts it sets the screen's gamma to zero,
  and sets it again every half second, since macOS can put the colour profile back as the displays
  change, logging at most once a minute that it found the colours back. It holds a display sleep
  assertion so the display never sleeps and the Mac never locks, and removes the same marker of this
  Mac. As the lid opens it puts the colours back. Anyone at the desk can use the unlocked Mac
  meanwhile. With the lid shut and no other screen it holds the Mac's own display on in the same
  way, so that the Mac joins my iPhone's hotspot by itself, which macOS refuses while the screen is
  locked. It does so on the charger, and on battery until the charge is down to the percentage in
  the file's `battery` line, and it lets go once the screen is locked. The Mac is unlocked while
  shut, so it locks the screen as the lid opens, or as a screen the file does not list is plugged
  in, and keeps the backlight down until the lock is there. The lock is a call into a private macOS
  framework, and when none has come after 2 seconds it puts the display to sleep, which locks the
  Mac too. With the lid shut for under 2 seconds, or without the `battery` line, it adds no lock. A
  display held on uses more battery, so leave the line out if you do not need the hotspot. With the
  lid open, the file's `idle` line gives the minutes with no touch after which it blacks the Mac's
  own screen, gamma and backlight both, while every app runs on, and its `left` line gives those
  after which it removes the marker too, so an open, unlocked Mac that nobody has touched for that
  long counts as left. Keep that one well above `idle`, since reading or a coffee leaves the Mac
  untouched for longer than a screen needs to stay lit. The next touch brings the screen back within
  about a quarter of a second. The backlight goes down to 1 nit then and whenever the lid is shut,
  through a cap on the brightness that macOS goes on setting for the light in the room, so lifting
  the cap brings that level back at once. A shut lid covers the light sensor, so in a brighter room
  macOS raises the level from there itself once the lid is open. A brightness set by a program would
  instead teach auto brightness that level for the light of that moment. The screen stays lit while
  an app such as a video or a call holds the display awake, apart from the `caffeinate` of
  `work-awake.sh` and Chrome's capture of a tab. With the lid open it adds no lock and no sleep of
  its own: the display sleeps and locks when it would have anyway. While no screen shows anything,
  so with that screen black and no other one lit, or with the lid shut and no lit screen outside the
  file, it hides every app with an open window, Finder apart, since macOS otherwise goes on drawing
  them for nobody. It quits nothing, and the apps run on, though a page in a hidden browser counts
  as a background tab. The next touch or an opened lid shows the same apps again, with the same one
  in front, and behind a lock screen they come back by the unlock. Apps the user had hidden stay
  hidden. It logs to `~/Library/Logs/lid-sleep.log`. Mac only, with no installer yet.
- [`overload`](../overload/install.sh): a menu bar app for the Mac. One item shows the battery: the
  percentage over a bar as full as it, yellow at 20% and red at 10%. The other stays hidden until
  something needs a look, then shows one symbol for the first that applies: the CPU, memory
  pressure, heat or a nearly full disk in red, no network or no internet in blue, a busy iPhone
  hotspot in orange and the hotspot itself in green. While `pause` below holds anything, it shows a
  purple pause symbol when nothing else applies. A click on either opens a menu with the CPU,
  memory, disk, battery and network, the apps using the most, recent events, Pause and Resume, which
  run `pause` and `resume` and note what they did under recent events, and Open at Login. Mac only.
  This builds [`overload.swift`](../overload/overload.swift) with
  [`Info.plist`](../overload/Info.plist) into `~/Applications` and starts it, and again after a
  change:
  ```zsh
  ~/.claude/overload/install.sh
  ```
- [`pause`](../pause/pause.sh): two terminal commands for when the CPU or memory runs out all at
  once, such as when a call starts while builds, containers and a local model run. `pause` freezes
  build and test processes with their children, pauses every running Docker container and unloads
  every model Ollama holds, then prints the free memory and what is still busy. `resume` undoes only
  what the pauses since the last resume did. A frozen test may time out once it runs again. The
  `overload` menu runs both too. Command names listed one per line in
  [`~/.claude/pause/more-names`](../pause/more-names) are frozen too.
  [`install.sh`](../pause/install.sh) links both names into `~/.local/bin`:
  ```zsh
  ~/.claude/pause/install.sh
  ```
- [`dock-gap`](../dock-gap/dock-gap-fix.swift): for a Mac whose Dock hides automatically. On macOS
  27 the hidden Dock's space can stay held, so maximized windows stop above the bottom of the
  screen. A background job notices that, sets the window server's Dock rectangle to zero height and
  restarts the Dock, so WindowManager and running apps take the new height too. When the space is
  still held it nudges the Dock's size and restarts the Dock and WindowManager. Then it grows back
  each maximized window that stayed short, which some apps' windows do while others grow back by
  themselves, and checks that each one grew. It logs each step to `~/Library/Logs/dock-gap-fix.log`.
  Growing the windows needs the Accessibility permission, called Device Control and Data Access in
  System Settings on macOS 27, which macOS asks for when the job starts.
  [`install.sh`](../dock-gap/install.sh) builds it, signs it and starts it at login, and again after
  a change:
  ```zsh
  ~/.claude/dock-gap/install.sh
  ```
  A file named `signing-identity` beside it, holding the name of one of your code signing
  certificates, lets a rebuild keep the permission. Without it, each rebuild asks again.
- [`display-maximise`](../display-maximise/display-maximise.swift): for a Mac you plug displays
  into. When a display is connected, each window that filled its screen before fills the screen it
  is now on again, once macOS has stopped moving windows around, and an app that quit with its
  windows filling the screen gets them filled again when it reopens. It logs each run to
  `~/Library/Logs/display-maximise.log` and needs the same Accessibility permission as `dock-gap`.
  [`install.sh`](../display-maximise/install.sh) builds it and starts it at login, with an optional
  `signing-identity` file beside it as for `dock-gap`:
  ```zsh
  ~/.claude/display-maximise/install.sh
  ```
- [`rustdesk-at-login`](../rustdesk-at-login/rustdesk-at-login.swift): for a Mac that should have
  RustDesk open after each login without its window in the way. RustDesk 1.5.5 shows its window at
  every start and has no option against it, so this opens RustDesk, hides the window as soon as it
  shows and gives the keyboard back to the app you were in. The window shows for under half a
  second. It logs each run to `~/Library/Logs/rustdesk-at-login.log`.
  [`install.sh`](../rustdesk-at-login/install.sh) builds it and starts it at login:
  ```zsh
  ~/.claude/rustdesk-at-login/install.sh
  ```
- [`rustdesk-airdrop`](../rustdesk-airdrop/rustdesk-airdrop.swift): for a Mac on Wi-Fi whose
  RustDesk picture stutters on a steady beat. AirDrop's direct link between devices takes the Mac's
  radio off the Wi-Fi channel for a moment again and again. A root service turns that link, `awdl0`,
  off while RustDesk has a session open and on again when it ends, so AirDrop does not work during a
  session. It knows a session by RustDesk's request to keep the display awake, and looks at it each
  time RustDesk writes to its log. It logs each change to `/var/log/rustdesk-airdrop.log`.
  [`install.sh`](../rustdesk-airdrop/install.sh) builds it, asks for your password and starts it
  with the Mac, with an optional `signing-identity` file beside it as for `dock-gap`. `--uninstall`
  removes it:
  ```zsh
  ~/.claude/rustdesk-airdrop/install.sh
  ```
- [`shot-relay`](../shot-relay/shot-relay.sh): for a Mac that gets pictures from an iPhone through
  the `iphone-shortcuts` below and shares `~/Misc` with another computer through Syncthing. A
  background job moves each file the shortcuts save in iCloud Drive > Shortcuts > iphone-shots into
  `~/Misc/iphone-shots`, once iCloud has downloaded it, so the other computer gets it too and iCloud
  Drive keeps none. It also copies the word `on` or `off` from `state/work-mode.txt` beside that
  folder to `~/Misc/.claude-away-push/work-mode`, which the `away-push` mod above reads, so a
  shortcut on the phone can switch work mode. It logs each move and each switch to
  `~/Library/Logs/shot-relay.log`. macOS asks once whether it may read iCloud Drive, and never asks
  for a job that runs a shell script directly, so
  [`shot-relay.swift`](../shot-relay/shot-relay.swift) is a small program that starts the script.
  [`install.sh`](../shot-relay/install.sh) builds it, signs it and starts it, with an optional
  `signing-identity` file beside it as for `dock-gap`:
  ```zsh
  ~/.claude/shot-relay/install.sh
  ```
- [`iphone-shortcuts`](iphone.md#shortcuts): the eight shortcuts my iPhone runs for Claude, as
  unsigned files. [`send-to-mac.plist`](../iphone-shortcuts/send-to-mac.plist) sends the newest
  photo, screenshot or video to the Mac on a double tap on the back of the phone, and
  [`send-photos-to-mac.plist`](../iphone-shortcuts/send-photos-to-mac.plist) sends the photos I
  share to it from the Share menu. [`airpods-in.plist`](../iphone-shortcuts/airpods-in.plist) and
  [`airpods-out.plist`](../iphone-shortcuts/airpods-out.plist) note whether the AirPods are in.
  [`car-volume.plist`](../iphone-shortcuts/car-volume.plist) and
  [`car-off.plist`](../iphone-shortcuts/car-off.plist) turn Do Not Disturb on and off and set the
  sound and the volume as the phone joins and leaves the car.
  [`work-mode-on.plist`](../iphone-shortcuts/work-mode-on.plist) and
  [`work-mode-off.plist`](../iphone-shortcuts/work-mode-off.plist) tell the computers whether the
  phone's Work Focus is on, for the `away-push` mod above. [My iPhone](iphone.md) says when each
  runs and how to sign one for the phone.
- [`cookie-bridge`](../cookie-bridge/host.py): you stay signed in to your sites in the Chrome that
  Claude in Chrome drives, without ever typing a password there. An extension in Firefox sends
  Firefox's cookies and each site's local storage, then every change, through
  [`host.py`](../cookie-bridge/host.py) to an extension in Chrome, or Chromium on Linux, which sets
  them. The host writes no readable cookie to disk, and container tabs and private windows stay in
  Firefox. [`sync.js`](../cookie-bridge/firefox/sync.js) does the same between Firefox on two
  computers: a site you sign in to on one is signed in on the other, and a sign-out goes over too.
  Each site's cookies travel as one file, encrypted with a key only the two Firefoxes can derive,
  through `~/Misc/.cookie-bridge`, in a folder that a file sync of yours, such as Syncthing, carries
  between them. Left out are Google, whose session ends when copied, Proton, whose renewal tokens
  work once, cookies that show a bot check was passed, cookies that end within a day or with the
  browser, and each site you list in `skip.txt` there. Where you had signed in on both, each keeps
  its own sign-in, unless the other holds all the same sign-in cookies and more. A site that keeps
  its sign-in in local storage still needs one on each computer. A site listed in `run/keep-out.txt`
  stays out of Chrome on that computer. [`install-host.sh`](../cookie-bridge/install-host.sh)
  registers the host for both browsers, and you add the extensions from
  [`firefox/`](../cookie-bridge/firefox/manifest.json) and
  [`chrome/`](../cookie-bridge/chrome/manifest.json) yourself.
  [`front-tab`](../cookie-bridge/front-tab) shows a tab of Claude's in Chrome's window without
  bringing Chrome in front of what you are doing. On KDE Plasma it also puts the hidden Chromium
  window back in the taskbar and raises it, without giving it focus.
  [`ungroup`](../cookie-bridge/ungroup) takes Claude's tabs out of their tab group before they
  close, so Chrome deletes the group rather than saving it on the bookmarks bar.
  [`close-tabs`](../cookie-bridge/close-tabs) closes Claude's tabs when a session is done with them,
  ungrouping each first, and keeps only a window's last tab, at a blank page.
- [`machine-sync`](../machine-sync/link-project-keys.sh): for two computers that share `~/.claude`
  through a file sync, one a Mac and one on Linux. Claude Code files each project's transcripts and
  memory under its full path, which differs between the two, so the script merges the folders of the
  second computer into the first's and links them, and both read and write the same memory. The
  [systemd units](../machine-sync/linux/claude-project-keys.path) run it whenever a project folder
  appears and every 10 minutes. It does nothing on the computer whose home a `canonical-home` file
  beside it names.
- [`hide-remote-rows.sh`](../hooks/hide-remote-rows.sh): the desktop app lists the transcripts on
  its computer, so a session you start there through Remote Control shows twice: under its name, and
  under its first prompt. Where a sync brings the transcripts of a second computer too, the app
  there adds an "Untitled" row that opens empty. At the start of such a session and at each prompt,
  since Claude Code takes the mark off at the second, the hook marks its transcript as archived,
  which leaves the second row out. It does the same for a session that `phone-sessions` below
  reopened.
- [`phone-sessions`](../phone-sessions/phone-sessions.sh): on a Linux computer that runs `claude
  remote-control` as a systemd service, the sessions you start from your phone end when the computer
  restarts, and their rows stay disconnected. This
  [service](../phone-sessions/phone-sessions.service) lists the open ones every minute and reopens
  them after a restart, with their conversation, name, model and effort. Each comes back at the
  claude.ai address it had, so the app shows no dead row beside it and a message sent meanwhile
  still arrives. Its title gets a phone and the computer's emoji, without the cache minutes the
  `session-usage` mod gives the others. One you archive closes for good, and one unused for 7 days
  is left closed. It needs tmux and jq. On a Mac,
  [`phone-sessions-mac.sh`](../phone-sessions/phone-sessions-mac.sh) does the same whenever the
  server stops, also when it gives up after 10 minutes without a network, as on a laptop that lost
  its Wi-Fi. [`install-mac.sh`](../phone-sessions/install-mac.sh) sets it up, for a server that runs
  as the LaunchAgent `local.claude.remote-control`.
- [`skills/commit-messages`](../skills/commit-messages/SKILL.md): how Claude writes a commit
  message: the order of its parts, the prompts behind the change, and what it leaves out or redacts.
- [`skills/pull-requests`](../skills/pull-requests/SKILL.md): how Claude writes a pull request: the
  description, the narrated video you check it from, and how it reviews one, running the test steps
  itself. Before it fixes a bug from an issue, Claude shows the bug with a failing test or a
  screenshot, and asks you when it can't. Before it opens a pull request, a separate agent that saw
  none of the work reviews the change, and Claude fixes what holds. Its `SKILL.md` keeps opening a
  pull request and its description, and names the file beside it that Claude reads before each other
  step: issues, test steps, reviews and merges, pictures and videos, and the repository's own
  settings.
- [`skills/pull-requests/pane-upload.sh`](../skills/pull-requests/pane-upload.sh): puts screenshots
  into a pull request through GitHub's own comment box, from a tab Claude drives in Chrome.
- [`pane-bridge.mjs`](../hooks/pane-bridge.mjs): gets files too big for Claude in Chrome's own
  upload into a site open in Chrome, through the site's own upload button, and saves what Claude
  draws there.
- [`chrome-background.sh`](../hooks/chrome-background.sh): opens the Chrome window Claude in Chrome
  needs to connect when Chrome has none and keeps Chrome hidden meanwhile, so it never lands on top
  of your work. The window's tab, [`chrome-anchor.html`](../hooks/chrome-anchor.html), closes itself
  when you come back to it. On a Mac it hides Chrome itself. On Linux with KDE Plasma, Chromium or
  Chrome starts with that tab as its only window, and
  [`chrome-anchor-kwin.js`](../hooks/chrome-anchor-kwin.js), a KWin script, hides the window as it
  opens. A second one, [`chrome-drawing-kwin.qml`](../hooks/chrome-drawing-kwin.qml), keeps that
  hidden window drawing, since KWin stops a minimized window and Claude's screenshots of its pages
  then time out. [`kwin-run.sh`](../hooks/kwin-run.sh) loads and runs both and the one `front-tab`
  uses, past a KWin quirk that otherwise leaves a new script unrun. There it also turns off the tab
  groups on the bookmarks bar before each start, since archiving a session leaves its tab group
  saved there and nothing on Linux can delete it. Its message says that Claude in Chrome connects
  about 3 minutes after the start, since the extension signs in again only then, so Claude waits
  that long before it calls the extension missing.
- [`windows.sh`](../hooks/windows.sh): lists the programs with a window on screen, without titles,
  so a session sees what its work left there before it asks whether to archive, with no picture of
  your screen.
- [`chrome-tabs-lost.sh`](../hooks/chrome-tabs-lost.sh): Claude in Chrome forgets which tabs were a
  session's when Chrome or the computer restarts. At your next prompt in such a session, this hook
  tells Claude which pages its tabs last showed, and Claude opens again the ones its work still
  waits on, such as a cart waiting for your go.
- [`skills/slack-draft`](../skills/slack-draft/SKILL.md): Claude drafts a Slack message and puts it
  on your clipboard with links and bold kept. You paste it and press send. Mac only.
- [`skills/share`](../skills/share/SKILL.md): say share, and Claude writes the conversation as
  Markdown, shows you what in it talks about people or plans, and after your go puts it on a
  `claude-sessions` branch of the private GitHub repository you work in, with its link.
- [`skills/chrome`](../skills/chrome/SKILL.md): how Claude works in your own Chrome: starting the
  extension hidden, reading the page before each click, uploading files, turning a page into a file
  and leaving sign-ins to you.
- [`skills/shopping`](../skills/shopping/SKILL.md): for buying in Finland. Claude ranks products by
  the number of reviews and their average before price, lists every rival with enough reviews, reads
  the shop's service and return rates and the independent tests, compares a variant line by line
  before calling it the same, looks for a cheaper way to the same need and checks what you already
  own. It knows where verkkokauppa.com keeps these figures.
- [`skills/message-drafts`](../skills/message-drafts/SKILL.md): the line and length limits for
  drafts you send outside Slack, such as Signal messages that do not wrap on a phone, notes that fit
  one screen and social media posts of at most 80 characters.
- [`skills/game-artwork`](../skills/game-artwork/SKILL.md): art for a game you add to Steam comes
  from real scans of the release, cropped to each Steam size, never stretched.
- [`skills/cachyos`](../skills/cachyos/SKILL.md): [my Linux desktop](linux.md), which runs CachyOS:
  upgrades vetted and staged by a timer, AUR packages built from plain git clones, the packages that
  look unused, one sudo prompt per task, screenshots that never take over an open Spectacle, config
  files that hold keys read by their key names alone, and [a reboot or suspend once the work is
  done](../skills/cachyos/reboot.md).
  [`reboot-when-idle.sh`](../skills/cachyos/reboot-when-idle.sh), started outside the session before
  anything can stop for an approval, waits until every session on the machine is done, and then runs
  [`poweroff-after.sh`](../skills/cachyos/poweroff-after.sh), which closes Steam and reboots. A
  greeting there also says when to type dream for the week to end at about 99% used at the weekly
  reset, which [`dream-when.sh`](../skills/cachyos/dream-when.sh) works out from the machine's own
  limits and dream run history. [`kwin-windows.sh`](../skills/cachyos/kwin-windows.sh) lists the
  open windows and captures one of them, with whatever covers it painted black.
- [`skills/gn`](../skills/gn/SKILL.md): good night on [my Linux desktop](linux.md).
  [`gn.sh`](../skills/gn/gn.sh) turns the Hue lights off, asks two system units of the desktop's own
  for dark RAM lights and covers every screen in black without powering it off, so Chrome and
  running sessions go on. Once [`sessions-at-work.sh`](../skills/gn/sessions-at-work.sh) has listed
  no session, no background work and no dream run and
  [`downloads-at-work.sh`](../skills/gn/downloads-at-work.sh) no Firefox download for 10 minutes on
  end, and nobody has touched the desktop, it closes Steam and powers the machine off, and the
  session gn was typed in is archived. The first key press or mouse move from 05:00 on, or a gm
  typed to Claude Code on either computer, brings the lights that show colours back. Its `daydream`
  mode does the same and leaves the machine on. Its `away` mode does it to the RAM lights and the
  screens while your phone is out, for a watcher of your own to start, and never powers off.
  Screenshots leave the black out, so Claude can still look at the desktop.
- [`skills/pages`](../skills/pages/SKILL.md): where a page Claude makes for you goes, and the check
  that a page meant for a glance fits one laptop screen.
- [`skills/emoji-and-stickers`](../skills/emoji-and-stickers/SKILL.md): when you add stickers or
  pick emoji by hand, Claude gives the few letters that find each emoji in the app's search.
- [`skills/scheduling`](../skills/scheduling/SKILL.md): Claude finds a meeting time from free and
  busy times alone, within hours you set, never reading other people's events.
- [`skills/security-news`](../skills/security-news/SKILL.md): the form of the list of software you
  maintain that [`security-news`](../security-news/install.sh) checks, and how Claude changes it
  when you say what you maintain and answers which security holes are open in it.
- [`skills/vpn-check`](../skills/vpn-check/SKILL.md): when a request fails in a way a VPN could
  cause, Claude checks whether yours is on before blaming it, and asks before any way around it.
- [`skills/portfolio-work`](../skills/portfolio-work/SKILL.md): for work you do to learn or show a
  skill, Claude teaches the norms behind it and leaves every choice to you.
- [`skills/models`](../skills/models/SKILL.md): which model and effort each kind of work runs on,
  with the benchmark scores behind each pick and what a response costs in my own sessions, so the
  picks are the strongest ones the plan's 5-hour limit carries through a working day: a subagent
  that only looks things up runs on a small model, and software, writing, research across many web
  pages, chart reading and most other work on Opus. A session on a cheaper model that is asked for
  hard software, such research or chart reading hands it to a copy of itself on the right model and
  effort, since it cannot switch its own. A prompt on another topic than the session's gets a new
  session at once, apart from a quick question. Every other task runs in the session you type it in,
  with no question and no session started for it, since handing a task on costs more than a cheaper
  model saves. While your plan's 5-hour or weekly limit is on pace to fill before it resets, a
  session asks before it moves a task up or starts work, such as a subagent, and offers a cheaper
  pick beside the usual one, unless you already said that usage does not matter for that work.
  `pace.sh` beside the skill works out that pace from how your own weeks have gone. When two fixes
  for the same fault have failed, an agent that knows only the symptoms looks for the cause afresh
  before a third. Work it starts also gets its machine: an Apple build or anything on the Mac goes
  to the Mac and anything on the Linux desktop to that desktop, as a prompt file that names the
  model and effort. `/dream` keeps both tables current from each new model's launch page and from
  the unofficial trackers that watch for a model quietly getting worse. `SKILL.md` holds the picks,
  and the files beside it the pace, the scores and what to do around a safeguards flag. Picks of
  your own go in `~/.claude/about-me/models.md`, which stays private and wins over the table.
- [`skills/local-dream`](../skills/local-dream/SKILL.md): while you are away, a model running on
  your own computer in Ollama reads your Claude Code transcripts for the corrections you made and
  for wasted work, and Whisper transcribes the meetings still waiting. It runs inside a macOS
  sandbox that refuses every connection but those to the machine itself, so it needs no network and
  can reach none. You say dream to start it and wake up to stop it, and it pauses within seconds
  whenever you touch the keyboard or trackpad, going on once you have left them alone for 10
  minutes. On battery it works only while the charge is above a percentage you set. What it finds
  are claims for a dream run to check, up to 12 a run, since a small model gets many wrong. It does
  nothing until you install Ollama and pull `gpt-oss:20b`.
- [`skills/recall`](../skills/recall/SKILL.md): one search over what your earlier Claude Code
  sessions said, your memory notes and your meeting notes, by keywords, by meaning and by regex, so
  Claude looks there before it asks you something it was told before. The index stays on your
  computer and the meaning part runs in Ollama there, so it costs none of your Claude plan. Without
  Ollama and `qwen3-embedding:0.6b` (about 640 MB) it searches by keywords alone. More files to
  index go in [`sources.txt`](../skills/recall/sources.txt) as a kind and a glob per line, mine
  being meeting notes and my private background files.
- [`skills/gm/clean-build-files.sh`](../skills/gm/clean-build-files.sh): gives back the disk space
  that old builds take on a Mac. It deletes the build folders of Xcode, Swift, Cargo and Gradle in
  `~/Projects`, `~/.cache/claude-builds` and Xcode's DerivedData that nothing has written to for 3
  days, so the next build of such a project starts from scratch. It keeps a folder that holds files
  Git tracks or a finished release, or that a program runs from. With `--list` it only shows what it
  would delete. My morning routine runs it, and that skill is private, so run it yourself or from a
  skill of your own.
- [`skills/test-value`](../skills/test-value/SKILL.md): how often a failing test in your Claude Code
  sessions caught a real mistake, per repository and month. It pairs each failing test run in your
  transcripts with the next passing one, has Sonnet label each pair as a real catch, a stale test, a
  test written before its code, noise or unclear, and keeps the labels so the next run sends only
  new pairs. Each machine labels its own sessions, through `claude -p` on your plan. After the
  report it offers a mutation pass, in which Stryker plants small bugs in code your sessions changed
  and a session adds a test for each one the suite missed.
- [`skills/mirror`](../skills/mirror/SKILL.md): how Claude keeps this copy and my own `~/.claude`
  the same, and what it must never publish here. Claude reads it only before it changes the setup,
  which keeps the rules every session reads shorter. Its `SKILL.md` names the file beside it that
  Claude reads before it changes a hook or the usage mod, or when a sync run stops.
- [`workflows/dream.js`](../workflows/dream.js): type `/dream` when you stop for the day. Many
  agents read your recent sessions, your setup and the Mac's own power log, which shows what drained
  the battery, and come back with suggested changes, each with a ready script, and scheduled tasks
  worth setting up, each asked about before it is created. It changes nothing in your setup by
  itself and stops before your usage limits, and in the chat it says only how much of them it used.
  Once a week it also checks whether each part of your setup earns its place: each rule in
  `CLAUDE.md` is followed, broken or never triggered, each hook helped, was noise or got in the way
  when it acted, and each skill was loaded and its result used, so one that never helps comes back
  as a proposal to change or remove it. Once a week it also looks for what makes you wait:
  [`dream/reply-times.sh`](../dream/reply-times.sh) measures from the transcripts how long each
  reply took and how much of that went to the model and to each kind of tool, compares the weeks,
  and keeps the times in `~/.claude/dream/reply-times/` after Claude Code deletes the transcripts.
  The run proposes ways to cut the wait that drop no check. The first run builds
  [`dream/reply-times.rs`](../dream/reply-times.rs), which needs Rust. Type `/dream review` in a new
  session to read its report and go through the changes. When
  [`dream/evals-checkout.txt`](../dream/evals-checkout.txt) names a copy of this repository, the
  review also reruns the [evals](evals.md) and publishes their numbers. When you keep a glossary at
  `~/.claude/on-demand/finnish-terms.md`, with a list headed "Keep the English word", and one headed
  "Use the Finnish word" in `finnish-words.md` beside it, `/dream` also reads the Finnish your
  sessions wrote and proposes entries for the terms from English it has none for: the Finnish
  Wikipedia's article title or a term bank decides the word, and a term with neither keeps its
  English one. Started with `unattended: true`, as a timer on a computer nobody sits at would, it
  stops before it reads anything when it cannot see your limits. When two computers share
  `~/.claude`, only one run goes at a time, and each run estimates from the earlier runs of its own
  computer, since their plans may differ. [`dream/projects.sh`](../dream/projects.sh) lists each
  computer's checkouts under `~/Projects` and `~/src` in `~/.claude/dream/projects/`, and a run
  audits a project that only the other computer has checked out from a partial clone of its origin
  under `~/.cache/claude-builds/dream/`. Before your sessions, each run reads the two pieces of
  project work, such as an audit or a comparison with a template, that have waited longest, once
  that is about a week, so a run short of usage still gets to them. On a Mac,
  [`dream/mac-copies.sh`](../dream/mac-copies.sh) copies the PowerLog rows, `pmset` logs and energy
  sampler files of the last days and the output of `claude doctor` into `~/.claude/dream/mac/`, so a
  run on the other computer reads the Mac's battery use and install from them and the Mac's next run
  starts where that reading ended. When one of them signs in to an account that may not read work,
  list the others' host names in `~/.claude/dream/work-hosts.txt`: there
  [`dream/work.sh`](../dream/work.sh) keeps out the repositories of the owners on the `owners=` line
  of `~/.claude/shared-memories.conf`, their memory and the sessions run on another computer or in
  their checkouts, and hands those sessions to the next run on a computer that may read them. Once a
  week it also reads the repositories in [`dream/skill-repos.txt`](../dream/skill-repos.txt) for
  skills worth borrowing from. Each proposal from there says what the skill runs, reads and sends,
  and a repository with text that tries to steer the AI past the skill's job is proposed off that
  list. One agent also scrolls your LinkedIn feed in Claude in Chrome, up to 40 posts, for anything
  your setup lacks. It keeps what your own connections posted in `~/.claude/dream/linkedin.jsonl`,
  and `/dream review` shows you those once. LinkedIn's user agreement bans automated reading and an
  account can be restricted for it, so take `linkedin` out of `SOURCES` in `dream.js` if you do not
  want that risk. When LinkedIn shows a warning the agent stops, and no run reads the feed again
  until you say so.

  The video shows one night of it, from the evening to the morning report, and how it works.

  https://github.com/user-attachments/assets/cdd8132b-2299-479e-95dd-306a0e4462cf

- [`agents/dream-worker.md`](../agents/dream-worker.md): a lighter agent for `/dream`, so it uses
  fewer tokens.
- [`agents/feed-reader.md`](../agents/feed-reader.md): the one agent of `/dream` that gets your
  browser, to scroll your LinkedIn feed. `feed-reader-guard.sh` keeps it to looking.

## OpenCode setup

- [`opencode/AGENTS.md`](../opencode/AGENTS.md): the rules OpenCode reads in every session,
  mirroring `~/.config/opencode/AGENTS.md`.
- [`opencode/opencode.jsonc`](../opencode/opencode.jsonc): the model, provider and MCP
  configuration, mirroring `~/.config/opencode/opencode.jsonc`. The browse entry uses
  `{env:HOME}` so no home path is published.
- [`opencode/plugins/ollama-on-demand.js`](../opencode/plugins/ollama-on-demand.js): the plugin that
  starts Ollama on demand, mirroring `~/.config/opencode/plugins/ollama-on-demand.js`.

Claude skips this checkout's OpenCode rules through `claudeMdExcludes` in `settings.json`.

## Only for this repo

- [`mirror-sync.sh`](../hooks/mirror-sync.sh): runs `sync.sh` in the background at the start of
  every prompt, so a change pushed from one computer reaches the other without my asking. It
  publishes nothing, and tells Claude once when something stops it.
- [`sync.sh`](../sync.sh): keeps this copy and my own `~/.claude` the same, and checks that nothing
  private gets published. It also stops on a shell script with a syntax error, a file this list
  leaves out, or a line in `CLAUDE.md`, the pull request skill, the README or these docs wider than
  100 characters, and commits no `CLAUDE.md` or file of `rules/` while the two together pass the
  byte count in `claude-md-budget.txt` until I cut something or raise the count, nor an on-demand
  rule too long for `on-demand.sh` to add whole. `--install` copies everything onto a new computer.
  A file deleted from `~/.claude` stays deleted, and comes back only when a pull or an uncommitted
  edit in this copy changes it.
- [`own-hunks.sh`](../hooks/own-hunks.sh): notes which changes each Claude window makes to the files
  published here, leaving out what other windows changed meanwhile, so `sync.sh --commit` publishes
  only the changes of the window that runs it. It waits for another window when its own change edits
  lines that window has not published yet, or when what it would publish holds a change that window
  noted and has not published.
- [`own-edits-committed.sh`](../hooks/own-edits-committed.sh): when a turn ends with a change the
  window made to a file published here still unpublished, and no other window has changed that file
  since, it sends Claude back once to publish it with `sync.sh --commit`, or to take it back out
  when it waits for your yes. A file that a helper Claude started is still changing waits until that
  helper is done.
- [`reflow.sh`](../reflow.sh): rewraps the paragraphs an edit changed in `CLAUDE.md`, the pull
  request skill, the README or these docs at 100 characters, in this copy and in `~/.claude`.
- [`test/dream-sim`](../test/dream-sim/): checks how `/dream` spends your usage. Not installed.
- [`test/hooks`](../test/hooks/checks.mjs): feeds every hook the input Claude Code sends it, in a
  throwaway home folder, and checks what it lets through. Not installed.
- [`test/recall`](../test/recall/checks.mjs): searches an index that `recall.py` cannot write, as in
  the sandbox. Not installed.
- [`test/rules`](../test/rules/adherence.mjs): counts how often Claude kept the rules in your own
  sessions of the last week. It prints counts only, never what was said.
- [`test/sync`](../test/sync/checks.mjs): runs `sync.sh` between a throwaway remote, copy and
  `~/.claude`, in the states a second computer leaves them in, and checks what it pulls and copies.
  Not installed.
- [`test/evals.mjs`](../test/evals.mjs): runs all of these and fills in [Evals](evals.md).

For the full details, open the file: every hook explains itself at the top, and so do `sync.sh` and
`dream.js`.
