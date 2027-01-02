# Hooks

Part of the `mirror` skill, whose `SKILL.md` says before which step to read this file.

## Hooks that back rules

- A hook that `settings.json` registers runs in every session of the machine while it is edited,
  so a change of more than one edit to it is made in a copy in the drafts folder, tested there and
  put in place with one `mv`. A hook that reads prompts is tested on a task notification, a peer
  session's message and a session's opening prompt from another session too, and acts on none of
  them unless they are what it is for.
- A `Stop` hook that sends a turn back asks for the closing message again in full, with what was
  missing or wrong put right in it and its closing question alone on the last line: "you do remember
  i wont read anything beyond this? just under" [2027-01-01], said with a picture of the line the
  desktop app draws for a send-back, "Hook re-prompted Claude, ran 3 commands", after a hook had
  Claude write only a corrected sentence under it and the answer stood above. Claude's reading: the
  user reads only what stands under the last such line, so the rule of `~/.claude/CLAUDE.md` on the
  turn's closing message holds for a sent-back turn too, and this outweighs "you keep calling some
  tools then you output the same message twice" [2027-01-01], which had the hooks ask for the
  missing part alone: the first copy stands above the line, where the user does not read. A hook
  that finds less to send back is the way to fewer repeats, never a shorter last message.
- A hook that reads a transcript takes its lines from `~/.claude/hooks/transcript-lines.sh`, or from
  the end with `tail`, and never runs `jq`, `grep` or `awk` on the whole file. A long session's
  passes 100 MB, and Claude Code cancels a hook at its limit without a word: a `Stop` hook then lets
  the reply through unchecked, and a prompt hook holds the prompt until the limit.
- A script that a mod starts on a timer runs for every open session, often over a dozen at once. It
  starts no run while its own last one goes, takes one lock for the whole machine, which a run that
  hangs loses after a set time, and reads a transcript on from where its last run stopped, since a
  long one passes 100 MB. Before the commit, one run is timed on the largest transcripts under
  `~/.claude/projects`, and the commit message gives the processor time that 14 open sessions would
  use in a minute.
- A `UserPromptSubmit` hook in `~/.claude/settings.json` runs `~/.claude/hooks/git-fetch-prune.sh`
  in the background on every prompt. Inside a repository with remotes it fetches all of them with
  pruning at most once every 15 minutes per repository, or again at the next prompt when the fetch
  failed, with every credential prompt disabled so it can never hang a prompt. It is a safety net,
  not a substitute for fetching before a decision. A `PreToolUse` hook,
  `~/.claude/hooks/git-fetch-before-remote-base.sh`, is that fetch for a command that branches,
  rebases, merges, hard-resets or adds a worktree from an `origin/` or `upstream/` ref, or only
  reads one, as `git log` and `git show` do, in the repository the command names: it runs the same
  script and waits, unless a fetch succeeded there in the last 2 minutes, 15 before a read. The
  command's own fetch stands in for it only outside the Bash sandbox, which hides the SSH key.
- A `Stop` hook, `~/.claude/hooks/stop-unreachable-claim.sh`, sends a turn back once when its
  closing message says in the first person that something could not be opened, read, reached, found
  or uploaded, and no Claude in Chrome tool ran since the prompt. Its phrase list is a heuristic
  that backs the rule in the `chrome` skill that tries Claude in Chrome before calling a page out of
  reach.
- A `Stop` hook, `~/.claude/hooks/stop-log.sh`, logs each step that auto mode, a built-in safety
  check, Claude in Chrome, computer use or a deny rule refused, and sends a turn back once when its
  closing message says in the first person that Claude won't or may not do something and the turn
  logged no stop with `stop-log.sh add`. It leaves out what the hooks of `settings.json` send back,
  hundreds of commands a week that are then written another way. Its phrase list is a heuristic,
  tuned on two weeks of closing messages, that backs the rule in `~/.claude/on-demand/stop-log.md`.
  The log in `~/.claude/dream/stops` is private and never mirrored.
- A `Stop` hook, `~/.claude/hooks/stop-gendered-pronoun.sh`, sends a turn back once when its closing
  message, or the recap or question of its next-step box, calls someone he, him, his, she or her
  outside code, quotes and links, unless the reply names a person whom `~/.claude/rules/pronouns.md`
  lists with those pronouns and their source. It backs the rule, in Claude Code's system prompt and
  in that file, that a person whose pronouns no source states is they.
- A `Stop` hook, `~/.claude/hooks/stop-woken-answer.sh`, sends a turn back once when another
  session's message or a background run's notice opened it and its closing message is under 40% as
  long as the reply before it, which has 1,500 characters or more. It backs the rule in
  `~/.claude/CLAUDE.md` that what the user is to read stands whole in the closing message, also when
  an earlier reply holds it.
- A `Stop` hook, `~/.claude/hooks/stop-prose-lint.sh`, sends a turn back once when its closing
  message, or the recap or question of its next-step box, names a company with its form Oy or Oyj
  outside a table, a text block and a line with a business ID, writes a dash or bullet character, a
  typographic quote, an arrow or an ellipsis character, opens with a Finnish yes word, points to an
  earlier reply or to text above, or gives a step with an if such as "if you haven't yet", outside
  code, quotes and links, and when a turn with no `wrap_up` call ends on a question over 100
  characters, on one that leaves the answer open, on one that asks to merge or open a pull request
  with no sentence on the app's missing button, or on one that asks to commit. It backs the Prose
  rules of `~/.claude/CLAUDE.md` that a pattern can check, and the bullets of
  `~/.claude/on-demand/next-step-box.md` on the merge question, on the app's other actions and on a
  question a button can answer.
- Two hooks back the two stack rules in `~/.claude/on-demand/local-stacks.md` and replace
  neither. A `Stop` hook, `~/.claude/hooks/stop-running-stack.sh`, sends a turn back once when it
  started a stack that is still up. A `PreToolUse` hook, `~/.claude/hooks/stack-held-by-peer.sh`,
  refuses another session's start, restart, stop or removal of a stack that an active session
  started.
- A `PreToolUse` hook, `~/.claude/hooks/cd-fall-through.sh`, refuses a Bash command with a part
  after a `cd` that runs when the `cd` failed, unless the `cd` goes into a directory that exists
  already. It backs the rule in `~/.claude/CLAUDE.md` on commands that run in another directory.
- `CLAUDE_BASH_MAINTAIN_PROJECT_WORKING_DIR` in the `env` of `settings.json` starts every Bash call
  in the session's start directory, whatever folder the call before moved to, as a subagent's calls
  always do. On Linux the sandbox leaves empty placeholders such as `.claude/.cc-writes` in the
  folder the shell sits in and in those between it and the start directory, and Syncthing carries
  them to the other machine from a folder it shares. It backs the rule in `~/.claude/CLAUDE.md` on
  commands that run in another directory.
- A `PreToolUse` hook, `~/.claude/hooks/no-tab-during-call.sh`, refuses on macOS a Claude in Chrome
  call that opens, loads or closes a tab while the system log shows Chrome holding the camera or the
  microphone. It backs the rule in the `chrome` skill on a call in a Chrome tab.
- A `PreToolUse` hook, `~/.claude/hooks/no-slack-app-jump.sh`, refuses a Claude in Chrome call that
  loads a Slack workspace link, `/archives/` or `/messages/`, and gives the web client's address for
  the same channel or message. It backs the rule in the `chrome` skill on reading Slack.
- A `PreToolUse` hook, `~/.claude/hooks/no-identity-override.sh`, refuses `-c user.name=` and `-c
  user.email=`, the `GIT_AUTHOR_*` and `GIT_COMMITTER_*` name and email variables, `git commit
  --author` and a name or address written out for `git config` in a container's script, and asks the
  user before `git config` sets or unsets a name or address. It backs the rule in
  `~/.claude/CLAUDE.md` that never overrides the git author.
- A `PostToolUse` hook, `~/.claude/hooks/detach-started-session.sh`, hands the `detach_session` step
  back to the model after each `start_session` and `hand_off_to_session` call, and the
  `archive_session` step of a spawner, a session with nothing left after the hand-over. It backs the
  rules in the `models` skill that no session nests under another and that a spawner archives
  itself. A `Stop` hook, `~/.claude/hooks/archive-when-done.sh`, backs the same rule for a spawner
  that ended its turn without archiving, and the rule in `~/.claude/CLAUDE.md` that a session with
  nothing left asks in its next-step box whether to archive it. It sends back a reply that gives the
  user numbered steps beside a background run and ends on no question too. It also checks a turn
  that another `Stop` hook sent back, and sends it back once more only until its own feedback stands
  in the turn.
- A `PostToolUse` hook, `~/.claude/hooks/models-current.sh`, adds, when the `models` skill loads,
  each model the session's system prompt lists in a higher version than that skill's files give for
  its family, or of a family they lack. It backs the rule in that skill on a model that came out
  after its last edit.
- A `PreToolUse` hook, `~/.claude/hooks/no-session-cards.sh`, refuses a `start_session` card, an
  "own_initiative" proposal or an "offer", and names the next-step box question in its place. It
  backs the rule in the `models` skill on offering a session.
- A `PostToolUse` hook, `~/.claude/hooks/git-submodule-update-after-switch.sh`, runs the update
  after every Bash command that switches and adds `git submodule status`, or the error that
  stopped the update, to the context. A switch given to the user still carries the update.
- While the user is at a machine, its listener in `~/.claude/presence` keeps
  `/tmp/claude-present-here` there, and `share-presence.sh` beside it keeps the file that
  `CLAUDE_CLIENT_PRESENCE_FILE` names while the user is at any machine, which the machines tell each
  other through the synced folder `~/Misc/.claude-presence`. A `PreToolUse` hook,
  `~/.claude/hooks/push-only-when-locked.sh`, refuses a push while that file is there, and the mod
  `~/.claude/mods/away-push` pushes the question a turn ends on once it is gone. The mod has Claude
  send the push in a turn of its own, which the `Notification` hook
  `~/.claude/hooks/away-push-wake.sh` starts, with `asyncRewake` and exit code 2, from a
  notification the mod raises and takes back, since the desktop app takes a prompt a mod submits for
  one from another device and then draws no next-step box until the user types there again. They
  back the `PushNotification` rules in `~/.claude/on-demand/notifications.md`.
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
  last fetched. On such a repository, a Pages site included, it also refuses once a push that is the
  first or changes the licences, unless `LICENSE` is the AGPL-3.0 and a `LICENSE-*` file holds CC
  BY-SA 4.0. It backs the rules on a repository's root and on the user's licences in the
  `pull-requests` skill.
- A `PreToolUse` hook, `~/.claude/hooks/own-repository.sh`, refuses once per session and part a
  `git add`, a `git commit` or a file write that puts a folder the last commit lacks beside the
  parts of a repository of the gh user's own, with no `upstream` remote, in which at least three
  such folders hold a `README.md` or `installing.md`. It backs the rule in `repository.md` of the
  `pull-requests` skill that a part made for one game goes into that game's own repository.
- A `PreToolUse` hook, `~/.claude/hooks/dream-sim-gate.sh`, runs `src/test/dream-sim/checks.mjs` of
  the checkout on a `dream.js` that a Workflow call starts by its path and refuses the run while a
  check fails, and `sync.sh --commit` refuses a commit naming `workflows/dream.js` or a file of
  `test/dream-sim/` while a check fails on `~/.claude/workflows/dream.js`. A run started by the name
  dream, as the timers start it, passes unchecked. Both back the rule in Running things of
  `~/.claude/CLAUDE.md` to run the verify command after meaningful edits.
- The hook `~/.claude/hooks/no-github-posts.sh`, which refuses a GitHub post that no prompt gave
  every word of, is switched off: no entry in `settings.json` runs it. The rule in
  `~/.claude/CLAUDE.md` that never posts on GitHub holds without it.
- The `Stop` hook `~/.claude/hooks/prompt-feedback-box.sh` sends a turn back once when a typed
  prompt opened it and none of the last three paragraphs of its last message, code blocks left out,
  speaks of the prompt, also by another word as in "Your question was clear", or gives it rewritten,
  in English or Finnish, or when they say the fault was Claude's and then that the prompt did not
  say something or that saying it would have saved a step, or own a fault and name no commit, `.md`
  file or path under `~/.claude` in a turn that wrote no rule, skill, hook or note, or say that a
  part of the prompt reads two ways and the turn built both readings, or that Claude picked or
  assumed something while the rewritten prompt holds no word to fill in, and marks a prompt that
  repeats a button's words, or of at most five words in any case after a reply that closed with a
  question. A message the desktop app sends by itself to resume a turn counts as part of that turn.
  It backs the Prompt feedback rules of `~/.claude/CLAUDE.md`, its Prose rule that a reply owning up
  to a mistake makes the change in the same turn, and its rule in Running things that a part of a
  request that reads two ways is asked before it is built.
- The `Stop` hook `usage-waiting.sh` has the `usage` mod close the tasks pane after a turn that ends
  with no background run in flight and the pane still shown. It sends no turn back. It backs the
  rule in `~/.claude/on-demand/background-runs.md` on the tasks pane.
- The `Stop` hook `~/.claude/hooks/missing-box-retry.sh` runs with `asyncRewake`, so it goes on in
  the background after the reply and its exit code 2 wakes the session. It has a reply's question
  asked again, without the reply, once per prompt when the desktop app dropped the side question
  that builds the next-step box after 10 seconds. It backs the rules in
  `~/.claude/on-demand/missing-box.md`.
- The `PostToolUse` hook `~/.claude/hooks/memory-plain-characters.sh` hands back every em dash in a
  memory file changed in the last two minutes. It backs the rule in
  `~/.claude/on-demand/memory-notes.md` on index lines.
- The `UserPromptSubmit` hook `~/.claude/hooks/safeguard-flag-suggest.sh` holds, once a session,
  the first typed prompt on Opus 5.6, Opus 5.5 or Fable 5.2 that holds a word from its list, such as
  exploit or injection, with a notice that suggests Sonnet 5.5 or a rewording. It also holds the
  first prompt sent to a session whose last reply a safeguards flag stopped, with a notice that
  suggests Sonnet 5.5 for a cyber or cryptanalysis flag, Opus 5.5 for a `frontier_llm` one and a new
  session for another category. Either way the next prompt goes through. It backs the rules on
  safeguard flags in the `models` skill.
- The `PermissionDenied` and `PostToolBatch` hook `~/.claude/hooks/run-allowed-bare.sh` notes a
  refused Bash command that starts with an allowed prefix and goes on only with trimming, such as
  a pipe into `tail` or a `git -C <dir> status`, and once the batch ends names the bare command,
  its rule and the rest for a call of its own. It backs the rule in Permissions of
  `~/.claude/CLAUDE.md` that runs an allowed command bare.
- The `SessionStart` hook `~/.claude/hooks/context-floor.sh` refuses nothing: after a compaction,
  when the last hour held at least three and two of the earlier ones left under 60,000 tokens of
  room, it tells the session to offer a new one. It backs the rule in `limits.md` of the `models`
  skill on a session with little room left after its compactions.
- The `PreToolUse` hook `~/.claude/hooks/safeguard-step-ask.sh` asks the user before a Bash, Read
  or Grep call on Opus 5.6, Opus 5.5 or Fable 5.2 reads a private key or certificate, the keychain's
  secrets, a licence, serial or DRM check, or a firmware or disk image, and names the move to Sonnet
  5.5.
  It backs the rule on safeguard flags in the `models` skill.
- The `UserPromptSubmit` hook `~/.claude/hooks/fart-report.sh` has pierumikki, on the computer that
  runs it with `--keep`, save the chair microphone's last 2 minutes when a prompt says no more than
  "farted", and names the file. It backs the last rule in `~/.claude/on-demand/microphone.md`.
- The `UserPromptSubmit` hook `~/.claude/hooks/toggl-month-end.sh` has a session check Toggl on the
  last day of a month, as the `toggl` skill's `month-end.md` says: whole at the day's first typed
  prompt, and after it at each prompt that the session judges to be work and no entry covers yet. It
  backs the bullet on Toggl hours in `~/.claude/on-demand/schedule.md`.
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
