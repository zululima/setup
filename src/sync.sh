#!/usr/bin/env bash

# Keeps the mirrored files in sync between the local Claude Code configuration
# directory and this checkout, with files under opencode/ also mirrored to and
# from the OpenCode configuration directory, in both directions, then scans
# everything that would be published for values that must stay private. Exits
# non-zero on a conflict or a scan hit, so nothing gets committed by reflex.
#
#   sync.sh            pull, reconcile, scan, show git status
#   sync.sh --install  copy every mirrored file from the checkout into the
#                      configuration directory (first run on a new machine);
#                      an existing file that differs is kept as <file>.bak
#   sync.sh --commit <message-file> <path>...
#                      sync, then commit the paths, . for everything, with the
#                      message, list what stays uncommitted and push, then
#                      commit and push the same paths in every mirror, the
#                      message gaining a line that names the commit here, then
#                      point every <URL>/tree/<hash> link to this repository or
#                      a mirror's in the open PRs of the gh user at the commit
#                      just pushed there when CLAUDE.md or the pull-requests or
#                      commit-messages skill changed there since the commit it
#                      pins, and list the PRs whose link still pins a commit
#                      older than such a change. Named paths of which none but
#                      PROMPTS.md has a change stop the run before the commit,
#                      and a message without the prompts heading the
#                      commit-messages skill gives stops it before the sync.
#
# Reconciling: a file the pull changed is installed locally, a file changed
# only in the checkout, its local copy still as committed, is installed
# locally too, and any other local change is copied into the checkout. Where
# that uncommitted checkout copy is one a run took from the local file, the
# local change was taken back since, and the checkout copy goes too. A file
# changed both locally and by the pull is copied into the checkout as well
# when its local copy holds the pulled change already, as it does once a file
# sync between two computers brought it over from the one that committed it:
# against the pulled version it removes no line the pull wrote and adds back
# no line the pull removed. Any other such file stops the run. So does a pull
# git refuses, such as one that would overwrite a change here to a file that
# is not mirrored; a fetch that fails, as when offline, does not. Literals
# listed one per line in sync-allow.txt are exempt from the scan.
#
# Refused pull: a pull refused only over mirrored files whose local copy holds
# the same bytes as the copy here, or changed since HEAD, runs after all. A
# copy here that differs from such a changed local copy, as when an earlier
# run copied the file in before the file sync brought a newer one, first gets
# the local copy, a JSON file in the key order below, as the reconciling would
# give it anyway. Those copies then go back to HEAD, which loses nothing while
# the local copy stands, the pull fast-forwards, and the reconciling above
# copies back what the local copy holds beyond the pulled commits. That is the
# state a file sync leaves when the other computer committed and pushed the
# file first. A change made only in the copy here, its local copy still as
# committed, keeps the pull refused, so no local copy is overwritten before a
# pull. A mirrored file missing locally is installed from here, unless it was
# there at the last run, as .git/sync-local-files records, and neither the
# pull changed it nor this checkout holds it uncommitted: the file sync
# removes the local copy when the other computer deletes it, before its
# commit can reach a pull here, as a rename there does too.
#
# Lock: hooks/mirror-sync.sh runs this on every prompt of every session, so
# a run takes .git/sync.lock, holding its process id, and waits for another
# that holds it. A run between another's pull and its installs would copy the
# old local file over the pulled one. Where .git cannot be written, as in the
# Bash tool's sandbox, the run stops at once instead of waiting on the lock.
#
# Layout: this script sits in src/ beside every mirrored file, under the names
# they have in the configuration directory, with OpenCode files under opencode/
# mirroring ~/.config/opencode, so the top of the repository holds
# only what GitHub reads there: README.md, the licences and .github/. A path
# after --commit may leave out src/. A tracked file anywhere else at the top
# fails the checks. The mirrors hold what src/ holds at their own top, with
# the README's links to src/ shortened to match. A list file or a commit-msg
# hook left from before src/ is moved or rewritten on the next run.
#
# Install log: each file installed into the configuration directory adds a
# line "<epoch> <path>" to .git/sync-installed.log, so
# hooks/claude-md-changed.sh can tell an install from a session's own edit.
#
# Checks: this script, reflow.sh and every mirrored shell script must parse,
# every mirrored file needs an entry in docs/what-you-get.md, its own or its
# folder's, and no prose line of CLAUDE.md, README.md, docs/ or the
# pull-requests skill may pass 100 columns, leaving out front matter, code
# blocks, tables and the evals block; reflow.sh rewraps the paragraphs an edit
# touched. When CLAUDE.md and the files of rules/ in the configuration
# directory, which load into every session too, together pass the byte count in
# claude-md-budget.txt, the sections of CLAUDE.md and those files get listed by
# size, and the check fails when --commit names CLAUDE.md or a file of rules/.
# A file of on-demand/ longer than the 9600 characters that hooks/on-demand.sh
# puts in the context, which then only names it for a Read, gets its length
# listed and fails the same way. A failed check, like a scan hit, stops the
# mirror copy and the commit.
#
# Key order: a mirrored JSON file changed locally is first put back into the
# key order the checkout has, when jq is installed, so a tool that writes the
# whole file back in its own order leaves a diff of the values alone.
#
# Literals listed one per line in sync-deny.txt, which git ignores, fail the
# scan wherever they appear, in any case: the names and labels of a private
# project. sync.sh --check-message <file> checks a commit message against the
# same list, for a commit-msg hook, less the literals listed one per line in
# sync-deny-skip.txt in the git directory of the repository it runs in, such
# as an employer's name in a repository the employer owns.
#
# Mirrors: directories listed one per line in sync-mirrors.txt, which git
# ignores, get a copy of every published file after a clean scan, for a second
# copy kept in another repository. A leading ~/ stands for the home directory.
# A file this checkout has deleted is removed from a mirror too. From the copy
# to the mirror's push, a run holds claude-clone.lock in the git directory of
# each mirror's clone, which hooks/share-memories.sh takes too before it writes
# there, and a lock older than 10 minutes counts as left behind. A clone with a
# rebase stopped halfway stops the run, and under --commit a rebase onto the
# fetched commits that stops is undone. Before that rebase, each copy that
# still holds the bytes of the file it was made from goes out of the way and
# is copied in again after it: a tracked one is put back to HEAD, and an
# untracked one that the fetched commits hold is removed. Git refuses the
# rebase over such an untracked file, as when the other computer pushed a new
# file first, and cannot apply its autostash over a tracked one that the
# fetched commits changed too.
#
# Private files: paths under the configuration directory listed one per line
# in sync-private.txt, which git ignores, are copied from there into every
# mirror and never into this checkout. They skip the identity and deny-list
# scans and keep the credential scans. Named after --commit they are committed
# in the mirrors only, and when they are all the run names, or the only ones
# with a change, nothing is committed here. --install takes each from the
# first mirror that has it.
#
# PROMPTS.md, when the checkout has one, is rebuilt by hooks/prompts-md.sh
# before the scan, with the commit message when there is one, and goes into
# every commit. A rebuild left uncommitted is dropped before the pull, which
# it would block, since every commit changes the file.
#
# Own edits: hooks/own-hunks.sh records each edit a session makes to a
# published file in .git/own-hunks/<session>, and --commit builds its commit
# in an index of its own, starting from HEAD. A named file that the session in
# CLAUDE_CODE_SESSION_ID has recorded edits of gets HEAD's version with those
# edits made in it in turn, any HEAD holds already skipped, so another
# session's changes stay in the work tree; any other named file, a new one, and
# every file for ., goes in whole. An edit that changes lines HEAD lacks stops
# the run with its diff, since it waits for the commit of the session that
# wrote them; deleting the session's lines for that path from its records lets
# the file go in whole instead. So that no commit takes another session's
# hunks, the run also stops on a version to commit that holds an edit another
# session recorded and HEAD lacks, and on a file that goes in whole and changed
# since a call of another session that watches it began, if that call began in
# the last 15 minutes and still runs. The checks then read the staged version
# of each named file and pass over the others, a scan hit in the work tree only
# keeps that file out of the mirror copy, each mirror commits the version
# committed here, and the session's records of the named files go once they
# are in.

set -euo pipefail

source_dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
opencode_dir="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
local_path() {
  case "$1" in
    opencode/*) printf '%s\n' "$opencode_dir/${1#opencode/}" ;;
    *) printf '%s\n' "$source_dir/$1" ;;
  esac
}
checkout="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$(dirname "$checkout")"
installed_log="$repo/.git/sync-installed.log"
{ : >> "$installed_log"; } 2>/dev/null || installed_log=/dev/null
copied_log="$repo/.git/sync-copied"

# Sets rp to the path in the repository of path $1 of src/, or of one of the
# files GitHub reads only at the root.
repo_path() {
  case "$1" in
    . | README.md | LICENSE* | .github | .github/*) rp="$1" ;;
    *) rp="src/$1" ;;
  esac
}

message_file=""
commit_paths=()
if [ "${1:-}" = "--commit" ]; then
  if [ ! -f "${2:-}" ]; then
    echo "sync: --commit needs a message file" >&2
    exit 2
  fi
  message_file="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
  if ! grep -q -x -F 'Prompts behind this commit, as given to Claude Code' "$message_file"; then
    echo "sync: the message has no prompts section; print it with ~/.claude/hooks/prompt-log.sh print --commit, as the commit-messages skill says" >&2
    exit 2
  fi
  shift 2
  if [ "$#" -eq 0 ]; then
    echo "sync: --commit needs the paths this session changed after the message file" >&2
    exit 2
  fi
  for path in "$@"; do
    path="${path#./}"
    path="${path#src/}"
    path="${path%/}"
    commit_paths+=("${path:-.}")
  done
fi

for list in sync-deny.txt sync-mirrors.txt sync-private.txt sync-allow.txt; do
  if [ ! -e "$checkout/$list" ] && { [ -L "$repo/$list" ] || [ -f "$repo/$list" ]; }; then
    mv "$repo/$list" "$checkout/$list"
  fi
done

deny_args=()
if [ -f "$checkout/sync-deny.txt" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      "" | "#"*) ;;
      *) deny_args+=(-e "$line") ;;
    esac
  done < "$checkout/sync-deny.txt"
fi

if [ "${1:-}" = "--check-message" ]; then
  skip="$(git rev-parse --git-common-dir 2>/dev/null || true)/sync-deny-skip.txt"
  if [ -f "$skip" ] && [ "${#deny_args[@]}" -gt 0 ]; then
    terms=("${deny_args[@]}")
    deny_args=()
    for ((i = 1; i < ${#terms[@]}; i += 2)); do
      grep -q -i -x -F -e "${terms[i]}" "$skip" || deny_args+=(-e "${terms[i]}")
    done
  fi
  if [ "${#deny_args[@]}" -gt 0 ] && grep -v '^#' "$2" | grep -n -i -F "${deny_args[@]}" >&2; then
    echo "sync: the commit message names a term from sync-deny.txt" >&2
    exit 1
  fi
  exit 0
fi

mirrored=(
  CLAUDE.md
  settings.json
  opencode/AGENTS.md
  opencode/opencode.jsonc
  opencode/plugins/credits/index.js
  opencode/plugins/credits/package.json
  opencode/plugins/credits/gui/plugin.toml
  opencode/plugins/credits/gui/init.ts
  opencode/plugins/ollama-on-demand.js
  hooks/calendar-free-busy-only.sh
  hooks/mirror-sync.sh
  hooks/git-fetch-prune.sh
  hooks/git-fetch-before-remote-base.sh
  hooks/git-prune-gone-branches.sh
  hooks/delete-leftover-branch.sh
  hooks/git-submodule-update-after-switch.sh
  hooks/check-not-piped.sh
  hooks/no-git-checkout.sh
  hooks/commit-message-width.sh
  hooks/commit-signoff.sh
  hooks/comment-density.sh
  hooks/no-identity-override.sh
  hooks/no-own-email-in-requests.sh
  hooks/no-secrets-in-commands.sh
  hooks/no-home-search.sh
  hooks/no-own-chrome.sh
  hooks/no-tab-during-call.sh
  hooks/no-slack-app-jump.sh
  hooks/feed-reader-guard.sh
  hooks/prompt-log.sh
  hooks/memory-plain-characters.sh
  hooks/claude-md-memory-index.sh
  hooks/share-memories.sh
  hooks/stop-running-stack.sh
  hooks/usage-log.sh
  hooks/stack-held-by-peer.sh
  hooks/claude-md-changed.sh
  hooks/no-github-posts.sh
  hooks/one-draft-pr-per-repo.sh
  hooks/prompt-feedback-box.sh
  hooks/archive-when-done.sh
  hooks/stop-done-first-button.sh
  hooks/no-meta-prompts.sh
  hooks/abbreviations-listed.sh
  hooks/prompts-md.sh
  hooks/prompts-md-current.sh
  hooks/cd-fall-through.sh
  hooks/run-allowed-bare.sh
  hooks/no-foreground-ci-wait.sh
  hooks/slack-user-search-own-workspace.sh
  hooks/detach-started-session.sh
  hooks/no-session-cards.sh
  hooks/permission-mode-changed.sh
  hooks/project-memory.sh
  hooks/drafts-folder-reuse.sh
  hooks/stop-unreachable-claim.sh
  hooks/stop-log.sh
  hooks/stop-gendered-pronoun.sh
  hooks/stop-links-whole.sh
  hooks/stop-woken-answer.sh
  hooks/stop-prose-lint.sh
  hooks/no-slow-binary-grep.sh
  hooks/zsh-colon-modifier.sh
  hooks/dream-sim-gate.sh
  hooks/own-hunks.sh
  hooks/own-edits-committed.sh
  hooks/push-only-when-locked.sh
  hooks/pane-bridge.mjs
  hooks/chrome-background.sh
  hooks/chrome-anchor.html
  hooks/chrome-anchor-kwin.js
  hooks/chrome-drawing-kwin.qml
  hooks/kwin-run.sh
  hooks/windows.sh
  hooks/chrome-tabs-lost.sh
  hooks/hide-remote-rows.sh
  hooks/work-awake.sh
  hooks/login-path.sh
  hooks/usage-waiting.sh
  hooks/side-question-no-compact.sh
  hooks/missing-box-check.sh
  hooks/missing-box-retry.sh
  hooks/away-push-wake.sh
  hooks/sync-conflicts.sh
  hooks/delete-sync-conflict.sh
  hooks/prompt-inbox.sh
  hooks/fart-report.sh
  hooks/toggl-month-end.sh
  hooks/transcript-lines.sh
  hooks/security-news.sh
  hooks/plan-limits.sh
  hooks/verify-gate.sh
  hooks/ask-recall.sh
  hooks/models-reread.sh
  hooks/models-current.sh
  hooks/skills-lost.sh
  hooks/context-floor.sh
  hooks/safeguard-flag-suggest.sh
  hooks/safeguard-step-ask.sh
  hooks/sessions-idle-wait.sh
  hooks/on-demand.sh
  hooks/honeytokens.sh
  hooks/readme-one-screen.sh
  hooks/root-rendered-only.sh
  hooks/own-repository.sh
  on-demand/app-automation.md
  on-demand/app-code.md
  on-demand/apps.md
  on-demand/away-mode.md
  on-demand/background-runs.md
  on-demand/cachyos-desktop.md
  on-demand/ci-workflows.md
  on-demand/code-signing.md
  on-demand/companies.md
  on-demand/connector-files.md
  on-demand/connectors.md
  on-demand/cv-review.md
  on-demand/cvss.md
  on-demand/data-checks.md
  on-demand/desktop-jobs.md
  on-demand/desktop-word.md
  on-demand/device-specs.md
  on-demand/downloads.md
  on-demand/drafts.md
  on-demand/dream-backlog.md
  on-demand/estimates.md
  on-demand/faults.md
  on-demand/fine-tune-queue.md
  on-demand/finnish-terms.md
  on-demand/finnish-terms-nostr.md
  on-demand/finnish-words.md
  on-demand/for-a-friend.md
  on-demand/forms.md
  on-demand/games.md
  on-demand/git-ssh.md
  on-demand/heavy-local-work.md
  on-demand/help-articles.md
  on-demand/in-place-edits.md
  on-demand/iphone-automations.md
  on-demand/iphone-cable.md
  on-demand/iphone-photos.md
  on-demand/iphone-shortcuts.md
  on-demand/later-costs.md
  on-demand/launch-changes.md
  on-demand/libreoffice.md
  on-demand/local-stacks.md
  on-demand/machine-settings.md
  on-demand/matching-a-reference.md
  on-demand/meeting-dates.md
  on-demand/meeting-facts.md
  on-demand/memory-notes.md
  on-demand/memory-sharing.md
  on-demand/microphone.md
  on-demand/missing-box-remote.md
  on-demand/missing-box.md
  on-demand/new-tools.md
  on-demand/next-step-box.md
  on-demand/no-folder.md
  on-demand/notifications.md
  on-demand/one-liners.md
  on-demand/other-machine.md
  on-demand/page-entry.md
  on-demand/phone-screens.md
  on-demand/plans.md
  on-demand/printing-secrets.md
  on-demand/process-checks.md
  on-demand/program-options.md
  on-demand/programs.md
  on-demand/qr-codes.md
  on-demand/read-aloud.md
  on-demand/read-before-asking.md
  on-demand/rebase-dates.md
  on-demand/release-docs.md
  on-demand/remote-branches.md
  on-demand/removals.md
  on-demand/reply-button.md
  on-demand/restarts.md
  on-demand/schedule.md
  on-demand/screen-captures.md
  on-demand/service-output.md
  on-demand/session-messages.md
  on-demand/shared-entries.md
  on-demand/shared-topics.md
  on-demand/sign-ins.md
  on-demand/simulators.md
  on-demand/sleep-settings.md
  on-demand/staging-links.md
  on-demand/stop-log.md
  on-demand/submodules.md
  on-demand/terminal-tabs.md
  on-demand/training-sets.md
  on-demand/uninstalls.md
  on-demand/unseen-machines.md
  on-demand/user-away.md
  on-demand/video.md
  on-demand/visual-checks.md
  on-demand/whereabouts.md
  rules/about-me.md
  rules/causes.md
  rules/known-abbreviations.md
  rules/machine-setups.md
  cookie-bridge/host.py
  cookie-bridge/install-host.sh
  cookie-bridge/front-tab
  cookie-bridge/ungroup
  cookie-bridge/close-tabs
  cookie-bridge/chrome/manifest.json
  cookie-bridge/chrome/background.js
  cookie-bridge/chrome/storage.js
  cookie-bridge/chrome/icons/16.png
  cookie-bridge/chrome/icons/48.png
  cookie-bridge/chrome/icons/128.png
  cookie-bridge/firefox/manifest.json
  cookie-bridge/firefox/background.js
  cookie-bridge/firefox/storage.js
  cookie-bridge/firefox/sync.js
  cookie-bridge/firefox/icons/16.png
  cookie-bridge/firefox/icons/48.png
  cookie-bridge/firefox/icons/128.png
  machine-sync/link-project-keys.sh
  machine-sync/linux/claude-project-keys.path
  machine-sync/linux/claude-project-keys.service
  machine-sync/linux/claude-project-keys.timer
  phone-sessions/phone-sessions.sh
  phone-sessions/phone-sessions.service
  phone-sessions/phone-sessions-mac.sh
  phone-sessions/install-mac.sh
  presence/install.sh
  presence/lock-listener.swift
  presence/lock-listener-kde.sh
  presence/share-presence.sh
  archive-banners/install.sh
  archive-banners/close-archive-banners.sh
  archive-banners/close-archive-banners.swift
  lid-sleep/lid-sleep.sh
  lid-sleep/display-black.swift
  lid-sleep/black-screens
  energy/install.sh
  energy/energy-sampler.swift
  energy/report.py
  security-news/install.sh
  security-news/Cargo.toml
  security-news/Cargo.lock
  security-news/src/main.rs
  security-news/src/list.rs
  security-news/src/feeds.rs
  security-news/src/osv.rs
  security-news/src/tools.rs
  overload/install.sh
  overload/overload.swift
  overload/Info.plist
  pause/pause.sh
  pause/install.sh
  pause/more-names
  dock-gap/install.sh
  display-maximise/install.sh
  display-maximise/display-maximise.swift
  dock-gap/dock-gap-fix.swift
  rustdesk-airdrop/install.sh
  rustdesk-airdrop/rustdesk-airdrop.swift
  shot-relay/install.sh
  shot-relay/shot-relay.swift
  shot-relay/shot-relay.sh
  iphone-shortcuts/send-to-mac.plist
  iphone-shortcuts/send-photos-to-mac.plist
  iphone-shortcuts/airpods-in.plist
  iphone-shortcuts/airpods-out.plist
  iphone-shortcuts/car-volume.plist
  iphone-shortcuts/car-off.plist
  iphone-shortcuts/work-mode-on.plist
  iphone-shortcuts/work-mode-off.plist
  mods/session-usage/.claude-plugin/plugin.json
  mods/session-usage/hooks/hooks.json
  mods/session-usage/hooks/register.ts
  mods/session-usage/hooks/register.test.ts
  mods/session-usage/types/index.d.ts
  mods/session-usage/usage.sh
  mods/session-usage/split-terminal.sh
  mods/session-usage/split-terminal.swift
  mods/archive-files/.claude-plugin/plugin.json
  mods/archive-files/hooks/hooks.json
  mods/archive-files/hooks/register.ts
  mods/archive-files/hooks/register.test.ts
  mods/archive-files/archive-files.sh
  mods/away-push/.claude-plugin/plugin.json
  mods/away-push/hooks/hooks.json
  mods/away-push/hooks/register.ts
  mods/away-push/hooks/register.test.ts
  mods/theme-everywhere/.claude-plugin/plugin.json
  mods/theme-everywhere/hooks/hooks.json
  mods/theme-everywhere/hooks/register.ts
  mods/theme-everywhere/hooks/register.test.ts
  mods/theme-by-charge/.claude-plugin/plugin.json
  mods/theme-by-charge/hooks/hooks.json
  mods/theme-by-charge/hooks/register.tsx
  mods/theme-by-charge/hooks/register.test.tsx
  mods/theme-by-charge/hooks/scenes/LICENSE
  mods/theme-by-charge/hooks/scenes/braille-stars.ts
  mods/theme-by-charge/hooks/scenes/classic.ts
  mods/theme-by-charge/hooks/scenes/departure-board.ts
  mods/theme-by-charge/hooks/scenes/dither-dunes.ts
  mods/theme-by-charge/hooks/scenes/vector-range.ts
  mods/theme-by-charge/theme.sh
  mods/whole-links/.claude-plugin/plugin.json
  mods/whole-links/hooks/hooks.json
  mods/whole-links/hooks/register.ts
  mods/whole-links/hooks/register.test.ts
  skills/commit-messages/SKILL.md
  skills/mirror/SKILL.md
  skills/mirror/hooks.md
  skills/mirror/usage-mod.md
  skills/mirror/sync.md
  skills/pull-requests/SKILL.md
  skills/pull-requests/issues.md
  skills/pull-requests/steps.md
  skills/pull-requests/review.md
  skills/pull-requests/pictures.md
  skills/pull-requests/repository.md
  skills/pull-requests/pane-upload.sh
  skills/slack-draft/SKILL.md
  skills/slack-draft/copy-rich.sh
  skills/share/SKILL.md
  skills/share/export-session.sh
  skills/share/share-session.sh
  skills/share/write-to-branch.sh
  skills/chrome/SKILL.md
  skills/shopping/SKILL.md
  skills/message-drafts/SKILL.md
  skills/game-artwork/SKILL.md
  skills/cachyos/SKILL.md
  skills/cachyos/poweroff-after.sh
  skills/cachyos/reboot-when-idle.sh
  skills/cachyos/dream-when.sh
  skills/cachyos/kwin-windows.sh
  skills/cachyos/reboot.md
  skills/gm/clean-build-files.sh
  skills/gn/SKILL.md
  skills/gn/gn.sh
  skills/gn/sessions-at-work.sh
  skills/gn/downloads-at-work.sh
  skills/emoji-and-stickers/SKILL.md
  skills/pages/SKILL.md
  skills/portfolio-work/SKILL.md
  skills/scheduling/SKILL.md
  skills/security-news/SKILL.md
  skills/vpn-check/SKILL.md
  skills/models/SKILL.md
  skills/models/limits.md
  skills/models/flags.md
  skills/models/pace.sh
  skills/local-dream/SKILL.md
  skills/local-dream/local-dream.sh
  skills/local-dream/no-internet.sb
  skills/recall/SKILL.md
  skills/recall/recall.py
  skills/recall/sources.txt
  skills/test-value/SKILL.md
  skills/test-value/test-value.py
  workflows/dream.js
  dream/skill-repos.txt
  dream/evals-checkout.txt
  dream/work.sh
  dream/projects.sh
  dream/mac-copies.sh
  dream/reply-times.sh
  dream/reply-times.rs
  agents/dream-worker.md
  agents/feed-reader.md
)

install_file() {
  [ -d "${2%/*}" ] || mkdir -p "${2%/*}"
  cp "$1" "$2"
  case "$2" in
    "$source_dir"/*) echo "$(date +%s) $2" >> "$installed_log" ;;
    "$checkout"/*) echo "$(git hash-object "$2") ${2#"$checkout"/}" >> "$copied_log" ;;
  esac
}

# The mirrors hold src/ at their top, so the links of the README lose it.
to_mirror() {
  if [ "$1" = README.md ]; then sed 's#](src/#](#g'; else cat; fi
}

same_file() {
  cmp -s "$1" "$2" 2>/dev/null
}

same_as_commit() {
  [ "$(git rev-parse --verify --quiet "$1:src/$2" || git rev-parse --verify --quiet "$1:$2")" = "$(git hash-object "$3")" ]
}

git_diff() {
  git -c core.quotePath=false diff --no-index --no-color --no-ext-diff -a "$@" || [ "$?" -eq 1 ]
}

is_mirrored() {
  local path
  for path in "${mirrored[@]}"; do
    [ "$path" != "$1" ] || return 0
  done
  return 1
}

# Prints the changed files that keep a fast-forward to the upstream from
# running. Fails when there is none, or when one of them is not a mirrored file
# whose copy here and local copy hold the same bytes.
pull_blockers() {
  local path name found=1
  git merge-base --is-ancestor HEAD '@{upstream}' 2>/dev/null || return 1
  while IFS= read -r path; do
    [ -n "$(git status --porcelain -- ":(literal)$path")" ] || continue
    name="${path#src/}"
    [ "$name" != "$path" ] && is_mirrored "$name" && git cat-file -e "HEAD:$path" 2>/dev/null &&
      [ -f "$checkout/$name" ] && same_file "$checkout/$name" "$(local_path "$name")" || return 1
    printf '%s\n' "$path"
    found=0
  done < <(git -c core.quotePath=false diff --name-only --no-renames HEAD '@{upstream}')
  return "$found"
}

# Gives the copy here of each changed file in the way of that fast-forward the
# local copy, when the local copy changed since HEAD and differs from it, as
# the reconciling would anyway. Fails when it copies none, or when a file in
# the way is not a mirrored file at HEAD with a local copy, or has a local copy
# still as committed, so a change made only here stays refused.
local_over_blockers() {
  local path copies=()
  git merge-base --is-ancestor HEAD '@{upstream}' 2>/dev/null || return 1
  while IFS= read -r path; do
    [ -n "$(git status --porcelain -- ":(literal)$path")" ] || continue
    [ "${path#src/}" != "$path" ] || return 1
    path="${path#src/}"
    is_mirrored "$path" && git cat-file -e "HEAD:src/$path" 2>/dev/null &&
      [ -f "$checkout/$path" ] && [ -f "$(local_path "$path")" ] || return 1
    same_file "$checkout/$path" "$(local_path "$path")" && continue
    same_as_commit HEAD "$path" "$(local_path "$path")" && return 1
    copies+=("$path")
  done < <(git -c core.quotePath=false diff --name-only --no-renames HEAD '@{upstream}')
  [ "${#copies[@]}" -gt 0 ] || return 1
  for path in "${copies[@]}"; do
    case "$path" in *.json) keep_key_order "$checkout/$path" "$(local_path "$path")" ;; esac
    cp "$(local_path "$path")" "$checkout/$path"
    echo "sync: $path took the local copy for the pull, as reconciling would give it"
  done
}

# True when file $3 holds the change path $2 took from commit $1 to HEAD:
# against HEAD's version it removes no line that change wrote, and where that
# change only removed lines it adds none of them back.
holds_pulled() {
  local dir held=1
  dir="$(mktemp -d)"
  git cat-file blob "$1:src/$2" > "$dir/before" 2>/dev/null ||
    git cat-file blob "$1:$2" > "$dir/before" 2>/dev/null || : > "$dir/before"
  if git cat-file blob "HEAD:src/$2" > "$dir/pulled" 2>/dev/null &&
    git_diff -U0 -- "$dir/before" "$dir/pulled" > "$dir/wrote" &&
    git_diff -U0 -- "$dir/pulled" "$3" > "$dir/kept" &&
    LC_ALL=C awk '
      function range(field, r,   f) {
        split(substr(field, 2), f, ",")
        r["at"] = f[1] + 0
        r["n"] = (2 in f) ? f[2] + 0 : 1
      }
      /^@@ / {
        range($2, old)
        range($3, new)
        hunk = 1
        gaps = 0
        removal = (!kept && new["n"] == 0)
        if (removal) gap[new["at"]] = 1
        if (!kept) for (i = 0; i < new["n"]; i++) wrote[new["at"] + i] = 1
        if (kept) {
          for (i = 0; i < old["n"]; i++) if ((old["at"] + i) in wrote) exit 1
          for (i = (old["n"] > 0 ? -1 : 0); i < old["n"] || i == 0; i++)
            if ((old["at"] + i) in gap) beside[++gaps] = old["at"] + i
        }
        next
      }
      !hunk { next }
      removal && /^-/ { gone[new["at"], substr($0, 2)] = 1 }
      kept && /^\+/ { for (i = 1; i <= gaps; i++) if ((beside[i], substr($0, 2)) in gone) exit 1 }
      ' "$dir/wrote" kept=1 "$dir/kept"; then
    held=0
  fi
  rm -rf "$dir"
  return "$held"
}

keep_key_order() {
  command -v jq >/dev/null 2>&1 || return 0
  same_file "$1" "$2" && return 0
  local ordered
  ordered="$(jq --slurpfile old "$1" '
    def order($o):
      if type == "object" and ($o | type) == "object" then
        . as $n
        | [($o | keys_unsorted[] | select(. as $k | $n | has($k))),
           ($n | keys_unsorted[] | select(. as $k | $o | has($k) | not))]
        | reduce .[] as $k ({}; .[$k] = ($n[$k] | order($o[$k])))
      else . end;
    order($old[0])' "$2" 2>/dev/null)" || return 0
  printf '%s\n' "$ordered" | cmp -s - "$2" || printf '%s\n' "$ordered" > "$2"
}

mirror_dirs=()
if [ -f "$checkout/sync-mirrors.txt" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      "") ;;
      "~/"*) mirror_dirs+=("$HOME/${line#"~/"}") ;;
      *) mirror_dirs+=("$line") ;;
    esac
  done < "$checkout/sync-mirrors.txt"
fi

# A commit-msg hook written before this script moved into src/ runs it from
# the root, where it is gone.
for dir in "$repo" ${mirror_dirs[@]+"${mirror_dirs[@]}"}; do
  hook="$(git -C "$dir" rev-parse --absolute-git-dir 2>/dev/null)/hooks/commit-msg" || continue
  if [ -f "$hook" ] && grep -q '/sync\.sh" --check-message' "$hook" && ! grep -q '/src/sync\.sh"' "$hook"; then
    { sed 's#/sync\.sh" --check-message#/src/sync.sh" --check-message#' "$hook" > "$hook.new" &&
      chmod +x "$hook.new" && mv "$hook.new" "$hook"; } 2>/dev/null || rm -f "$hook.new" 2>/dev/null || true
  fi
done

private=()
if [ -f "$checkout/sync-private.txt" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      "" | "#"*) ;;
      *) private+=("$line") ;;
    esac
  done < "$checkout/sync-private.txt"
fi

is_private() {
  local path
  for path in ${private[@]+"${private[@]}"}; do
    [ "$path" != "$1" ] || return 0
  done
  return 1
}

if [ "${1:-}" = "--install" ]; then
  for path in "${mirrored[@]}"; do
    target="$(local_path "$path")"
    if [ -f "$target" ] && ! same_file "$checkout/$path" "$target"; then
      cp "$target" "$target.bak"
    fi
    install_file "$checkout/$path" "$target"
  done
  for path in ${private[@]+"${private[@]}"}; do
    target="$source_dir/$path"
    for dir in ${mirror_dirs[@]+"${mirror_dirs[@]}"}; do
      if [ -f "$dir/$path" ]; then
        if [ -f "$target" ] && ! same_file "$dir/$path" "$target"; then
          cp "$target" "$target.bak"
        fi
        install_file "$dir/$path" "$target"
        break
      fi
    done
  done
  exit 0
fi

public_paths=()
private_paths=()
for path in ${commit_paths[@]+"${commit_paths[@]}"}; do
  if is_private "$path"; then
    private_paths+=("$path")
  else
    public_paths+=("$path")
  fi
done

lock="$repo/.git/sync.lock"
if [ ! -w "$repo/.git" ]; then
  echo "sync: $repo/.git is not writable, as in the Bash tool's sandbox; run sync.sh bare, in a Bash call of its own" >&2
  exit 1
fi
waited=0
until (set -o noclobber; echo "$$" > "$lock") 2>/dev/null; do
  holder="$(cat "$lock" 2>/dev/null || true)"
  if [ -n "$holder" ] && ! kill -0 "$holder" 2>/dev/null; then
    rm -f "$lock"
    continue
  fi
  if [ "$waited" -ge 120 ]; then
    echo "sync: run $holder still holds $lock" >&2
    exit 1
  fi
  sleep 1
  waited=$((waited + 1))
done
clone_locks=()
lock_clone() {
  local clone_lock="$1/claude-clone.lock" held tries=0
  for held in ${clone_locks[@]+"${clone_locks[@]}"}; do
    [ "$held" != "$clone_lock" ] || return 0
  done
  until mkdir "$clone_lock" 2>/dev/null; do
    tries=$((tries + 1))
    [ "$tries" -le 660 ] || return 1
    find "$clone_lock" -maxdepth 0 -mmin +10 -exec rmdir {} \; 2>/dev/null || true
    sleep 1
  done
  clone_locks+=("$clone_lock")
}
release_clones() {
  local held
  for held in ${clone_locks[@]+"${clone_locks[@]}"}; do
    rmdir "$held" 2>/dev/null || true
  done
  clone_locks=()
}
stage_dir=""
trap 'rm -f "$lock"; release_clones; [ -z "$stage_dir" ] || rm -rf "$stage_dir"' EXIT

cd "$repo"
before="$(git rev-parse HEAD)"
failed=0
if git fetch --quiet 2>/dev/null; then
  git restore -- src/PROMPTS.md 2>/dev/null || true
  refused=0
  merge_error="$(git merge --ff-only --quiet '@{upstream}' 2>&1)" || refused=1
  if [ "$refused" -eq 1 ] &&
    { blockers="$(pull_blockers)" || { local_over_blockers && blockers="$(pull_blockers)"; }; }; then
    while IFS= read -r path; do
      git restore --source=HEAD --staged --worktree -- ":(literal)$path"
      echo "sync: ${path#src/} put back to HEAD for the pull, the local copy holds the same bytes"
    done <<< "$blockers"
    refused=0
    merge_error="$(git merge --ff-only --quiet '@{upstream}' 2>&1)" || refused=1
  fi
  if [ "$refused" -eq 1 ]; then
    printf 'sync: pull refused, reconciling against the local HEAD only\n%s\n' "$merge_error" >&2
    failed=1
  fi
else
  echo "sync: fetch failed, reconciling against the local HEAD only" >&2
fi

had_file="$(git rev-parse --absolute-git-dir)/sync-local-files"
deleted_here=()
pulled_files=$'\n'"$(git -c core.quotePath=false diff --name-only --no-renames "$before" HEAD)"$'\n'
pulled() {
  case "$pulled_files" in *$'\n'"src/$1"$'\n'*) return 0 ;; esac
  return 1
}
for path in "${mirrored[@]}"; do
  local_file="$(local_path "$path")"
  repo_file="$checkout/$path"
  if [ ! -f "$local_file" ]; then
    if git rev-parse --verify --quiet '@{upstream}' >/dev/null 2>&1 &&
      ! git cat-file -e "@{upstream}:src/$path" 2>/dev/null; then
      echo "sync: $path is gone upstream, left out locally"
    elif ! grep -Fxq -- "$path" "$had_file" 2>/dev/null || pulled "$path" ||
      ! same_as_commit HEAD "$path" "$repo_file"; then
      install_file "$repo_file" "$local_file"
    else
      deleted_here+=("$path")
    fi
    continue
  fi
  if ! pulled "$path"; then
    case "$path" in *.json) keep_key_order "$repo_file" "$local_file" ;; esac
    if ! same_file "$local_file" "$repo_file"; then
      if same_as_commit HEAD "$path" "$local_file" &&
        grep -Fxqs -- "$(git hash-object "$repo_file") $path" "$copied_log"; then
        dropped="$(git hash-object -w "$repo_file")"
        cp "$local_file" "$repo_file"
        echo "sync: $path was put back locally, so the checkout copy of the change goes too, kept as git blob $dropped"
      elif same_as_commit HEAD "$path" "$local_file"; then
        install_file "$repo_file" "$local_file"
        echo "sync: $path changed only in the checkout, installed locally"
      else
        install_file "$local_file" "$repo_file"
      fi
    fi
  elif same_as_commit "$before" "$path" "$local_file"; then
    install_file "$repo_file" "$local_file"
  elif ! same_file "$local_file" "$repo_file"; then
    if holds_pulled "$before" "$path" "$local_file"; then
      install_file "$local_file" "$repo_file"
    else
      echo "sync: $path changed both locally and in the pulled commits, merge by hand" >&2
      failed=1
    fi
  fi
done
# A copy committed or changed since is the checkout's own from here on.
if [ -f "$copied_log" ]; then
  while read -r blob path; do
    [ "$(git hash-object "$checkout/$path" 2>/dev/null)" != "$blob" ] ||
      same_as_commit HEAD "$path" "$checkout/$path" || printf '%s %s\n' "$blob" "$path"
  done < "$copied_log" | sort -u > "$copied_log.tmp" && mv "$copied_log.tmp" "$copied_log"
fi
{
  for path in "${mirrored[@]}"; do
    if [ -f "$(local_path "$path")" ]; then printf '%s\n' "$path"; fi
  done
  for path in ${deleted_here[@]+"${deleted_here[@]}"}; do printf '%s\n' "$path"; done
} > "$had_file.tmp" && mv "$had_file.tmp" "$had_file"
if [ "${#deleted_here[@]}" -gt 0 ]; then
  shown="$(printf '%s, ' "${deleted_here[@]:0:5}")"
  shown="${shown%, }"
  [ "${#deleted_here[@]}" -le 5 ] || shown="$shown and $((${#deleted_here[@]} - 5)) more"
  echo "sync: deleted locally and changed by no pull, so left out: $shown"
fi

set_public_git() {
  local path
  public_git=()
  for path in ${public_paths[@]+"${public_paths[@]}"}; do
    repo_path "$path"
    public_git+=("$rp")
  done
}

set_public_git
if [ -n "$message_file" ] && [ "${commit_paths[*]}" != . ] && { [ "${#public_paths[@]}" -eq 0 ] ||
  [ -z "$(git status --porcelain -- "${public_git[@]}" ':(exclude)src/PROMPTS.md')" ]; }; then
  if [ "${#private_paths[@]}" -eq 0 ]; then
    echo "sync: none of the named paths changed, nothing committed" >&2
    exit 1
  fi
  public_paths=()
fi

stage_git() {
  GIT_INDEX_FILE="$stage_dir/index" git "$@"
}

names() {
  local path
  for path in ${public_paths[@]+"${public_paths[@]}"}; do
    path="${path#./}"
    path="${path%/}"
    case "$1" in "$path" | "$path"/*) return 0 ;; esac
    [ "$path" != . ] || return 0
  done
  return 1
}

check_copy() {
  repo_path "$1"
  if [ -z "$message_file" ]; then
    printf '%s\n' "$rp"
  elif [ "${#public_paths[@]}" -gt 0 ] && names "$1" && [ -f "$stage_dir/tree/$rp" ]; then
    printf '%s\n' "$stage_dir/tree/$rp"
  fi
}

# Prints file $1 with the change from file $2 to file $3 made in it. Fails when
# the change touches lines of $2 that $1 lacks; an insertion beside them goes
# next to the line of both it follows or precedes, and where $1 has lines
# there that $2 lacks, among them where work tree file $4 has it.
merge_edit() {
  local nl
  git_diff -U0 -- "$2" "$1" > "$stage_dir/pc" && git_diff -U0 -- "$2" "$3" > "$stage_dir/pq" &&
    git_diff -U0 -- "$3" "$1" > "$stage_dir/qc" && git_diff -U0 -- "$1" "$4" > "$stage_dir/cw" || return 1
  nl=$(($(tail -c 1 "$1" | wc -l)))
  [ $(($(tail -c 1 "$2" | wc -l))) -eq $(($(tail -c 1 "$3" | wc -l))) ] || nl=$(($(tail -c 1 "$3" | wc -l)))
  LC_ALL=C awk -v c="$1" -v p="$2" -v q="$3" -v d="$stage_dir" -v nl="$nl" '
    function lines(file, L,   line, n) {
      while ((getline line < file) > 0) L[++n] = line
      close(file)
      return n
    }
    function hunks(file, H, A,   line, f, r, n) {
      while ((getline line < file) > 0) {
        if (line ~ /^@@ /) {
          split(line, f, " ")
          split(substr(f[2], 2), r, ","); H[++n, "a"] = r[1] + 0; H[n, "n"] = (2 in r) ? r[2] + 0 : 1
          split(substr(f[3], 2), r, ","); H[n, "b"] = r[1] + 0; H[n, "m"] = (2 in r) ? r[2] + 0 : 1
        } else if (n && line ~ /^\+/) A[n, ++H[n, "k"]] = substr(line, 2)
      }
      close(file)
      return n
    }
    function align(H, n, np, common, pos,   h, i, j, from) {
      i = j = 1
      for (h = 1; h <= n; h++) {
        from = H[h, "n"] > 0 ? H[h, "a"] : H[h, "a"] + 1
        while (i < from) { common[i] = 1; pos[i++] = j++ }
        i = from + H[h, "n"]
        j = (H[h, "m"] > 0 ? H[h, "b"] : H[h, "b"] + 1) + H[h, "m"]
      }
      while (i <= np) { common[i] = 1; pos[i++] = j++ }
      return j - 1
    }
    function held(lo, hi,   x, at, last) {
      for (x = lo; x <= hi; x++) {
        if (x < 1) at = 0
        else if (x > nq) at = nc + 1
        else if (x in inq) at = posq[x]
        else return 0
        if (x > lo && at != last + 1) return 0
        last = at
      }
      return 1
    }
    function place(lo, hi, h, m, x,   g, s, i, same) {
      for (g = 1; g <= ncw; g++) {
        if (CW[g, "n"] != 0 || CW[g, "a"] < lo || CW[g, "a"] > hi) continue
        for (s = 0; s + m <= CW[g, "m"]; s++) {
          same = 1
          for (i = 1; i <= m && same; i++) if (CWA[g, s + i] != A[h, i]) same = 0
          if (same) return CW[g, "a"]
        }
      }
      return x
    }
    BEGIN {
      nc = lines(c, C); np = lines(p, P); nq = lines(q, Q)
      n = hunks(d "/pc", PC, PCA)
      if (align(PC, n, np, inp, posp) != nc) exit 2
      n = hunks(d "/qc", QC, QCA)
      if (align(QC, n, nq, inq, posq) != nc) exit 2
      ncw = hunks(d "/cw", CW, CWA)
      n = hunks(d "/pq", H, A)
      for (h = 1; h <= n; h++) {
        a = H[h, "a"]; k = H[h, "n"]; b = H[h, "b"]; m = H[h, "m"]
        text = ""
        for (i = 1; i <= m; i++) text = text A[h, i] "\n"
        mine = 1
        for (i = a; i < a + k; i++) if (!(i in inp)) mine = 0
        if (m > 0 && (k == 0 || !mine) && held(b - 1, b + m)) continue
        if (!mine) exit 1
        if (k > 0) {
          if (posp[a + k - 1] - posp[a] != k - 1) exit 1
          end[posp[a]] = posp[a + k - 1]; put[posp[a]] = text
          continue
        }
        if (a >= 1 && !(a in inp) && a < np && !((a + 1) in inp)) exit 1
        lo = 0
        for (i = a; i >= 1; i--) if (i in inp) { lo = posp[i]; break }
        hi = nc
        for (i = a + 1; i <= np; i++) if (i in inp) { hi = posp[i] - 1; break }
        x = (a == 0 || (a in inp)) ? lo : hi
        if (lo < hi) x = place(lo, hi, h, m, x)
        add[x] = add[x] text
      }
      out = ""
      i = 0
      while (i <= nc) {
        out = out add[i]
        if (++i > nc) break
        if (i in end) { out = out put[i]; i = end[i] }
        else out = out C[i] "\n"
      }
      if (!nl) sub(/\n$/, "", out)
      printf "%s", out
    }'
}

replay() {
  local before after path
  repo_path "$1"
  git cat-file blob "HEAD:$rp" > "$stage_dir/own"
  while read -r before after path; do
    [ "$path" = "$1" ] || continue
    if ! git cat-file blob "$before" > "$stage_dir/before" 2>/dev/null ||
      ! git cat-file blob "$after" > "$stage_dir/after" 2>/dev/null; then
      echo "sync: an edit of $1 in $records is gone from the object store, left out" >&2
      continue
    fi
    if ! merge_edit "$stage_dir/own" "$stage_dir/before" "$stage_dir/after" "$rp" > "$stage_dir/next"; then
      echo "sync: this edit of $1 changes lines only the work tree holds, so it waits for the commit of the session that wrote them:" >&2
      git_diff -U2 -- "$stage_dir/before" "$stage_dir/after" | sed 1,4d >&2
      echo "sync: when no session will commit them, deleting the lines for $1 in $records commits it whole" >&2
      return 1
    fi
    mv "$stage_dir/next" "$stage_dir/own"
  done < "$records"
  cat "$stage_dir/own"
}

# Succeeds when file $1 holds the change from blob $2 to blob $3: taking that
# change back out of it leaves it different.
holds() {
  git cat-file blob "$2" > "$stage_dir/from" 2>/dev/null && git cat-file blob "$3" > "$stage_dir/to" 2>/dev/null &&
    merge_edit "$1" "$stage_dir/to" "$stage_dir/from" "$1" > "$stage_dir/undone" 2>/dev/null &&
    ! cmp -s "$1" "$stage_dir/undone"
}

records=""
case "${CLAUDE_CODE_SESSION_ID:-}" in
  "" | *[^A-Za-z0-9_-]*) ;;
  *) records="$repo/.git/own-hunks/$CLAUDE_CODE_SESSION_ID" ;;
esac
if [ -n "$message_file" ] && [ "${#public_paths[@]}" -gt 0 ]; then
  stage_dir="$(mktemp -d)"
  stage_git read-tree HEAD
  stage_git add -A -- "${public_git[@]}"
  replayed=$'\n'
  case " ${public_paths[*]} " in
    *" . "*) ;;
    *)
      while IFS= read -r path; do
        repo_path "$path"
        names "$path" && git cat-file -e "HEAD:$rp" 2>/dev/null &&
          [ -n "$(stage_git ls-files -- "$rp")" ] || continue
        replay "$path" > "$stage_dir/staged" || exit 1
        mode="$(stage_git ls-files -s -- "$rp" | cut -d ' ' -f 1)"
        blob="$(git hash-object -w --no-filters "$stage_dir/staged")"
        stage_git update-index --cacheinfo "$mode,$blob,$rp"
        replayed="$replayed$path"$'\n'
      done < <([ ! -f "$records" ] || cut -d ' ' -f 3- "$records" | sort -u)
      ;;
  esac
  if stage_git diff --cached --quiet HEAD; then
    if [ "${#private_paths[@]}" -eq 0 ]; then
      echo "sync: none of the named paths holds a change of this session's, nothing committed" >&2
      exit 1
    fi
    public_paths=()
  fi
fi

if [ -n "$message_file" ] && [ "${#public_paths[@]}" -gt 0 ]; then
  others=0
  while IFS= read -r -d '' rp; do
    path="${rp#src/}"
    git cat-file blob "HEAD:$rp" > "$stage_dir/at-head" 2>/dev/null &&
      stage_git cat-file blob ":$rp" > "$stage_dir/to-commit" 2>/dev/null || continue
    for other in "$repo/.git/own-hunks"/*; do
      [ -f "$other" ] && [ "$other" != "$records" ] && lines="$(grep -F " $path" "$other" 2>/dev/null)" || continue
      while read -r from to edited; do
        [ "$edited" = "$path" ] && holds "$stage_dir/to-commit" "$from" "$to" &&
          ! holds "$stage_dir/at-head" "$from" "$to" || continue
        echo "sync: $path would take this edit, which session ${other##*/} recorded and has not committed:" >&2
        git_diff -U2 -- "$stage_dir/from" "$stage_dir/to" | sed 1,4d >&2
        others=1
      done <<< "$lines"
    done
    case "$replayed" in *$'\n'"$path"$'\n'*) continue ;; esac
    while IFS= read -r call; do
      watch="$(awk -F '\t' -v p="$path" 'NR > 2 && $2 == p { print $1 "\t" $3; exit }' "$call" 2>/dev/null)" &&
        [ -n "$watch" ] && [ "${watch%%$'\t'*}" != "$(git hash-object --no-filters "${watch#*$'\t'}" 2>/dev/null)" ] || continue
      echo "sync: $path goes in whole and changed since a tool call began that has not ended, unless a hook refused it: ${call#"$repo/"}" >&2
      others=1
    done < <(find "$repo/.git/own-hunks/pending" -type f ! -name '*.seen' ! -name "${CLAUDE_CODE_SESSION_ID:-none}.*" -mmin -15 2>/dev/null)
  done < <(stage_git diff --cached --name-only -z HEAD)
  if [ "$others" -ne 0 ]; then
    echo "sync: nothing committed; run again once that session has committed the edit or the call has ended, or once the edit's line, when the edit is this session's own, or the refused call's file is gone" >&2
    exit 1
  fi
fi

if [ -f "$checkout/PROMPTS.md" ]; then
  if [ -n "$message_file" ] && [ "${#public_paths[@]}" -gt 0 ]; then
    "$checkout/hooks/prompts-md.sh" --message "$message_file"
    case " ${public_paths[*]} " in *" . "* | *" PROMPTS.md "*) ;; *) public_paths+=(PROMPTS.md) ;; esac
    stage_git add -- src/PROMPTS.md
  else
    "$checkout/hooks/prompts-md.sh"
  fi
fi
set_public_git
if [ -n "$message_file" ] && [ "${#public_paths[@]}" -gt 0 ]; then
  stage_git ls-files -z -- "${public_git[@]}" |
    stage_git checkout-index -z --stdin --prefix="$stage_dir/tree/"
fi

allow_args=()
if [ -f "$checkout/sync-allow.txt" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    if [ -n "$line" ]; then
      allow_args+=(-e "$line")
    fi
  done < "$checkout/sync-allow.txt"
fi

files=()
scan_files=()
while IFS= read -r -d '' path; do
  [ -e "$path" ] || continue
  files+=("$path")
  case "$path" in LICENSE*|src/sync-allow.txt) continue ;; esac
  scan_files+=("$path")
done < <(git ls-files -z --cached --others --exclude-standard)
if [ -n "$message_file" ] && [ "${#public_paths[@]}" -gt 0 ]; then
  while IFS= read -r -d '' path; do
    case "$path" in LICENSE*|src/sync-allow.txt) continue ;; esac
    [ ! -f "$stage_dir/tree/$path" ] || scan_files+=("$stage_dir/tree/$path")
  done < <(stage_git ls-files -z -- "${public_git[@]}")
fi
stray="$({
  git ls-files -z
  [ -z "$stage_dir" ] || stage_git ls-files -z
} | tr '\0' '\n' | cut -d / -f 1 | sort -u | grep -v -x -E 'README\.md|LICENSE.*|\.github|src' || true)"
if [ -n "$stray" ]; then
  echo "sync: the top of the repository holds only what GitHub reads there, move these into src/:" >&2
  printf '%s\n' "$stray" | sed 's/^/  /' >&2
  failed=1
fi
held=$'\n'
if [ "${#scan_files[@]}" -eq 0 ]; then
  exit "$failed"
fi

scan() {
  local label="$1"
  shift
  local hits
  hits="$(grep -n "$@" -- "${scan_files[@]}" 2>/dev/null || true)"
  if [ -n "$hits" ] && [ "${#allow_args[@]}" -gt 0 ]; then
    hits="$(printf '%s\n' "$hits" | grep -v -F "${allow_args[@]}" || true)"
  fi
  if [ -n "$hits" ] && [ -n "$message_file" ]; then
    while IFS= read -r hit; do
      printf 'sync: %s in %s, kept out of the mirror copy\n' "$label" "$hit" >&2
      held="$held${hit%%:*}"$'\n'
    done < <(printf '%s\n' "$hits" | grep -v '^/' | cut -d: -f1,2)
    hits="$(printf '%s\n' "$hits" | grep '^/' || true)"
    [ -z "$stage_dir" ] || hits="${hits//"$stage_dir/tree/"/}"
  fi
  if [ -n "$hits" ]; then
    printf 'sync: %s in\n' "$label" >&2
    printf '%s\n' "$hits" | cut -d: -f1,2 | sed 's/^/  /' >&2
    failed=1
  fi
}

private_values=("$HOME")
login="$(id -un)"
if [ "$login" != root ]; then
  private_values+=("$login")
fi
for key in user.name user.email; do
  value="$(git config --global "$key" 2>/dev/null || true)"
  if [ -n "$value" ]; then
    private_values+=("$value")
  fi
  case "$value" in *@*) private_values+=("${value#*@}") ;; esac
done
for value in "${private_values[@]}"; do
  scan "local identity" -i -F -e "$value"
done

scan "home path" -E -e '/(Users|home)/[A-Za-z0-9._-]+'
if [ "${#deny_args[@]}" -gt 0 ]; then
  scan "term from sync-deny.txt" -i -F "${deny_args[@]}"
fi
scan "email address" -E -e '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
scan_credentials() {
  scan "credential-like string$1" -E \
    -e '(gh[pousr]|github_pat)_[A-Za-z0-9_]{20,}' \
    -e 'sk-[A-Za-z0-9_-]{16,}' \
    -e 'xox[abprs]-[A-Za-z0-9-]+' \
    -e 'AKIA[0-9A-Z]{16}' \
    -e 'AIza[0-9A-Za-z_-]{35}' \
    -e 'eyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}' \
    -e '-----BEGIN [A-Z ]*PRIVATE KEY-----' \
    -e 'npm_[A-Za-z0-9]{36}' \
    -e 'glpat-[A-Za-z0-9_-]{20,}' \
    -e 'sbp_[a-f0-9]{40}' \
    -e '[sr]k_live_[A-Za-z0-9]{20,}'
  scan "credential-like assignment$1" -i -E \
    -e '(api[_-]?key|secret|token|passw(or)?d)[^A-Za-z0-9]{0,3}[:=][^A-Za-z0-9]{0,3}[A-Za-z0-9/+_.-]{16,}'
  local quote="[\`'\"]?" lit="[^\$\`'\"[:space:]<{][^\`'\"[:space:]]{7,}"
  scan "password in a command$1" -i -E \
    -e "(pgpassword|mysql_pwd|sshpass)=$quote$lit" \
    -e "sshpass +-p *$quote$lit" \
    -e "(mysql|mariadb|mysqldump)[^|;&]* -p$quote$lit" \
    -e "--password[= ]$quote$lit" \
    -e "authorization: *(bearer|basic|token) +$lit" \
    -e "(x-api-key|private-token): *$lit" \
    -e "://[^/[:space:]:@]+:[^\$/[:space:]@<{][^/[:space:]@]{5,}@[a-z0-9-]+\.[a-z]"
}
scan_credentials ""

scan_files=()
for path in ${private[@]+"${private[@]}"}; do
  if [ -f "$source_dir/$path" ]; then
    scan_files+=("$source_dir/$path")
  else
    echo "sync: private file $path is missing locally, its mirror copies stay as they are" >&2
  fi
done
if [ "${#scan_files[@]}" -gt 0 ]; then
  scan_credentials " in a private file"
fi

syntax_check() {
  case "$(head -n 1 "$1")" in
    *zsh*) if command -v zsh >/dev/null; then zsh -n "$1"; fi ;;
    *) bash -n "$1" ;;
  esac
}
for path in sync.sh reflow.sh "${mirrored[@]}"; do
  copy="$(check_copy "$path")"
  case "$copy" in *.sh) syntax_check "$copy" || failed=1 ;; esac
done
for path in ${scan_files[@]+"${scan_files[@]}"}; do
  case "$path" in *.sh) syntax_check "$path" || failed=1 ;; esac
done
entries="$(grep -o '(\.\./[^)]*)' src/docs/what-you-get.md || true)"
for path in "${mirrored[@]}"; do
  entry="$path"
  until case "$entries" in *"(../$entry)"* | *"(../$entry/"*) true ;; *) false ;; esac; do
    case "$entry" in
      */*/*) entry="${entry%/*}" ;;
      *)
        echo "sync: src/docs/what-you-get.md has no entry for $path" >&2
        failed=1
        break
        ;;
    esac
  done
done
long_files=()
for path in CLAUDE.md README.md "$checkout"/docs/*.md "$checkout"/skills/pull-requests/*.md; do
  copy="$(check_copy "${path#"$checkout/"}")"
  [ -z "$copy" ] || long_files+=("$copy")
done
long=""
[ "${#long_files[@]}" -eq 0 ] || long="$(LC_ALL=C awk '
  FNR == 1 { front = ($0 == "---"); code = 0; evals = 0 }
  front { if (FNR > 1 && $0 == "---") front = 0; next }
  /^[ \t]*```/ { code = !code; next }
  /^<!-- evals:start -->/ { evals = 1 }
  /^<!-- evals:end -->/ { evals = 0; next }
  code || evals || /^[ \t]*\|/ { next }
  { s = $0; gsub(/[\200-\277]/, "", s) }
  length(s) > 100 { print "  " FILENAME ":" FNR }
' "${long_files[@]}")"
[ -z "$stage_dir" ] || long="${long//"$stage_dir/tree/"/}"
if [ -n "$long" ]; then
  printf 'sync: line over 100 columns in\n%s\n' "$long" >&2
  printf 'sync: %s rewraps them, run it on its own\n' "$checkout/reflow.sh" >&2
  failed=1
fi

for path in "${mirrored[@]}"; do
  case "$path" in on-demand/*.md) ;; *) continue ;; esac
  copy="$(check_copy "$path")"
  [ -n "$copy" ] && [ -f "$copy" ] || continue
  text="$(awk 'NR == 1 && $0 == "---" { fm = 1; next } fm && $0 == "---" { fm = 0; next }
    !fm && (seen || $0 != "") { seen = 1; print }' "$copy")"
  chunk="From ~/.claude/$path:"$'\n\n'"$text"
  [ "${#chunk}" -gt 9600 ] || continue
  printf 'sync: %s is %s characters in the context, over the 9600 that\n' "$path" "${#chunk}" >&2
  echo "sync: hooks/on-demand.sh puts there, so each trigger only names it for a Read" >&2
  if names "$path"; then
    echo "sync: --commit refuses it until a part moves to a file with triggers of its own" >&2
    failed=1
  fi
done

# A compaction gives back only the first 20,000 characters of a SKILL.md. A
# commit that names a longer one, a private one too, says so and goes on.
for path in ${commit_paths[@]+"${commit_paths[@]}"}; do
  case "$path" in skills/*/SKILL.md) [ -f "$source_dir/$path" ] || continue ;; *) continue ;; esac
  size="$(wc -m < "$source_dir/$path" | tr -d ' ')"
  [ "$size" -gt 20000 ] || continue
  echo "sync: $path is $size characters and a compaction gives back 20000: move a section into a file beside it" >&2
done

if [ -f src/claude-md-budget.txt ]; then
  claude_md="$(check_copy CLAUDE.md)"
  claude_md_size="$(wc -c < "${claude_md:-src/CLAUDE.md}" | tr -d ' ')"
  always_size="$claude_md_size"
  for rule in "$source_dir"/rules/*.md; do
    if [ -f "$rule" ]; then always_size=$((always_size + $(wc -c < "$rule"))); fi
  done
  claude_md_budget="$(tr -d ' \n' < src/claude-md-budget.txt)"
  if [ "$always_size" -gt "$claude_md_budget" ]; then
    printf 'sync: CLAUDE.md and rules/ are %s bytes, %s over claude-md-budget.txt, by part:\n' \
      "$always_size" "$((always_size - claude_md_budget))" >&2
    {
      LC_ALL=C awk '/^## / { name = $0 } name != "" { size[name] += length($0) + 1 }
        END { for (s in size) printf "  %6d %s\n", size[s], s }' "${claude_md:-src/CLAUDE.md}"
      for rule in "$source_dir"/rules/*.md; do
        if [ -f "$rule" ]; then printf '  %6d rules/%s\n' "$(($(wc -c < "$rule")))" "${rule##*/}"; fi
      done
    } | sort -rn >&2
    echo "sync: --commit refuses CLAUDE.md and rules/ until they fit, the mirror skill says how to make room" >&2
    case " ${public_paths[*]+${public_paths[*]}} " in
      *" . "* | *" CLAUDE.md "* | *" ./CLAUDE.md "* | *" rules"* | *" ./rules"*) failed=1 ;;
    esac
  fi
fi

if [ -n "$message_file" ] && [ -f src/test/dream-sim/checks.mjs ] && [ -f "$source_dir/workflows/dream.js" ] \
  && command -v node >/dev/null 2>&1; then
  dream_named=0
  for dream_path in workflows/dream.js "$checkout"/test/dream-sim/*; do
    if names "${dream_path#"$checkout/"}"; then dream_named=1; fi
  done
  if [ "$dream_named" -eq 1 ] && ! dream_sim="$(node src/test/dream-sim/checks.mjs "$source_dir/workflows/dream.js" 2>&1)"; then
    printf 'sync: the dream simulation fails on %s:\n' "$source_dir/workflows/dream.js" >&2
    printf '%s\n' "$dream_sim" | grep -E '^[[:space:]]*FAIL' >&2 || printf '%s\n' "$dream_sim" | tail -n 5 | cut -c1-300 >&2
    echo "sync: --commit refuses workflows/dream.js and test/dream-sim/ until its checks pass" >&2
    failed=1
  fi
fi

if [ "$failed" -eq 0 ] && [ "${#mirror_dirs[@]}" -gt 0 ]; then
  for dir in "${mirror_dirs[@]}"; do
    if [ ! -d "$dir" ]; then
      echo "sync: mirror directory $dir does not exist" >&2
      failed=1
      continue
    fi
    clone="$(git -C "$dir" rev-parse --absolute-git-dir 2>/dev/null)" || clone=""
    if [ -n "$clone" ]; then
      if ! lock_clone "$clone"; then
        echo "sync: could not take $clone/claude-clone.lock" >&2
        failed=1
        continue
      fi
      if [ -d "$clone/rebase-merge" ] || [ -d "$clone/rebase-apply" ]; then
        echo "sync: a rebase stopped halfway in $dir, finish it with git rebase --continue there or undo it with git rebase --abort" >&2
        failed=1
        continue
      fi
    fi
    for path in "${files[@]}"; do
      case "$held" in *$'\n'"$path"$'\n'*) continue ;; esac
      if [ "$path" = README.md ]; then
        to_mirror README.md < "$repo/README.md" > "$dir/README.md"
      else
        same_file "$repo/$path" "$dir/${path#src/}" || install_file "$repo/$path" "$dir/${path#src/}"
      fi
    done
    for path in ${private[@]+"${private[@]}"}; do
      if [ -f "$source_dir/$path" ]; then
        same_file "$source_dir/$path" "$dir/$path" || install_file "$source_dir/$path" "$dir/$path"
      fi
    done
    published=$'\n'"$(printf '%s\n' "${files[@]#src/}")"$'\n'
    while IFS= read -r path; do
      path="${path#src/}"
      [ -n "$path" ] || continue
      case "$published" in *$'\n'"$path"$'\n'*) continue ;; esac
      rm -f "$dir/$path"
    done < <({
      git log --no-renames --diff-filter=D --name-only --format=
      git diff --cached --no-renames --diff-filter=D --name-only
      git ls-files --deleted
    } | sort -u)
    [ -n "$message_file" ] || echo "sync: published files copied into $dir, commit there too"
  done
fi

git status --short

if [ -n "$message_file" ] && [ "$failed" -ne 0 ]; then
  echo "sync: nothing committed, fix the above first" >&2
elif [ -n "$message_file" ]; then
  committed=0
  if [ "${#public_paths[@]}" -gt 0 ]; then
    if stage_git diff --cached --quiet HEAD; then
      echo "sync: nothing to commit here" >&2
    else
      stage_git commit -q -F "$message_file"
      git reset -q -- "${public_git[@]}"
      committed=1
      if [ -f "$records" ]; then
        while IFS= read -r line; do
          names "${line#* * }" || printf '%s\n' "$line"
        done < "$records" > "$records.left"
        if [ -s "$records.left" ]; then
          mv "$records.left" "$records"
        else
          rm -f "$records" "$records.left"
        fi
      fi
    fi
  fi
  left="$(git status --short)"
  [ -z "$left" ] || printf 'sync: left uncommitted\n%s\n' "$left"
  git push -q
  hash="$(git rev-parse --short HEAD)"
  echo "sync: $hash pushed"
  mirror_message="$(mktemp)"
  if [ "$committed" -eq 1 ]; then
    awk -v line="Mirrors $(basename "$repo") $hash." '
      done == 0 && /^Prompts behind this commit/ { print line; print ""; done = 1 }
      { print }
      END { if (done == 0) { print ""; print line } }
    ' "$message_file" > "$mirror_message"
  else
    cp "$message_file" "$mirror_message"
  fi
  mirror_paths=(${public_paths[@]+"${public_paths[@]}"} ${private_paths[@]+"${private_paths[@]}"})
  for dir in ${mirror_dirs[@]+"${mirror_dirs[@]}"}; do
    git -C "$dir" fetch -q
    aside=()
    while IFS= read -r -d '' path; do
      if is_private "$path"; then
        from="$source_dir/$path"
      else
        case "$published" in *$'\n'"$path"$'\n'*) ;; *) continue ;; esac
        repo_path "$path"
        case "$held" in *$'\n'"$rp"$'\n'*) continue ;; esac
        from="$repo/$rp"
      fi
      [ -f "$dir/$path" ] && [ -f "$from" ] &&
        [ "$(git hash-object "$dir/$path")" = "$(to_mirror "$path" < "$from" | git hash-object --stdin)" ] || continue
      if git -C "$dir" ls-files --error-unmatch -- ":(literal)$path" > /dev/null 2>&1; then
        git -C "$dir" restore --source=HEAD --staged --worktree -- ":(literal)$path"
      elif git -C "$dir" cat-file -e "@{upstream}:./$path" 2>/dev/null; then
        rm -f "$dir/$path"
      else
        continue
      fi
      aside+=("$from" "$path")
    done < <(git -C "$dir" ls-files -z --modified --others --exclude-standard)
    stopped=0
    if ! git -C "$dir" rebase -q --autostash --committer-date-is-author-date; then
      git -C "$dir" rebase --abort 2>/dev/null || true
      stopped=1
    fi
    for ((i = 0; i < ${#aside[@]}; i += 2)); do
      if [ "${aside[i + 1]}" = README.md ]; then
        to_mirror README.md < "${aside[i]}" > "$dir/README.md"
      else
        install_file "${aside[i]}" "$dir/${aside[i + 1]}"
      fi
    done
    if [ "$stopped" -eq 1 ]; then
      echo "sync: the rebase onto the fetched commits stopped in $dir and is undone, nothing committed there" >&2
      failed=1
      continue
    fi
    if [ "${#public_paths[@]}" -gt 0 ]; then
      while IFS=$'\t' read -r -d '' object path; do
        path="${path#src/}"
        mkdir -p "$(dirname "$dir/$path")"
        git cat-file blob "${object##* }" | to_mirror "$path" > "$dir/$path"
        case "$object" in 100755*) chmod +x "$dir/$path" ;; esac
      done < <(git ls-tree -r -z HEAD -- "${public_git[@]}")
    fi
    git -C "$dir" add -A -- "${mirror_paths[@]}"
    git -C "$dir" diff --cached --quiet -- "${mirror_paths[@]}" ||
      git -C "$dir" commit -q -F "$mirror_message" -- "${mirror_paths[@]}"
    git -C "$dir" push -q
    echo "sync: $(git -C "$dir" rev-parse --short HEAD) pushed in $dir"
  done
  release_clones
  rm -f "$mirror_message"
  if command -v gh >/dev/null 2>&1; then
    https_url() { git -C "$1" remote get-url origin | sed -E 's#^git@([^:]+):#https://\1/#; s#\.git$##'; }
    repo_urls=("$(https_url .)")
    pins=("${repo_urls[0]}/tree/$(git rev-parse HEAD)")
    repo_dirs=(.)
    repo_tops=(src/)
    for dir in ${mirror_dirs[@]+"${mirror_dirs[@]}"}; do
      url="$(https_url "$dir")" || continue
      repo_urls+=("$url")
      repo_dirs+=("$dir")
      repo_tops+=("$(git -C "$dir" rev-parse --show-prefix)")
      pins+=("$url/tree/$(git -C "$dir" rev-parse HEAD)")
    done
    # Succeeds when body $1 links repo_urls[$2] at a commit whose CLAUDE.md and
    # pull-requests and commit-messages skills are the same as at HEAD in
    # repo_dirs[$2], so the rules the body was checked against still stand and
    # its link stays as it is. repo_tops[$2] is the folder that holds them in
    # that repository: src/, or the one a mirror lies in. A commit from before
    # the move into src/ holds them at the top.
    rules_stand() {
      local pinned top part
      [[ "$1" =~ "${repo_urls[$2]}/tree/"([0-9a-f]{40}) ]] || return 1
      pinned="${BASH_REMATCH[1]}"
      top="${repo_tops[$2]}"
      git -C "${repo_dirs[$2]}" cat-file -e "$pinned:${top}CLAUDE.md" 2>/dev/null || top=""
      for part in CLAUDE.md skills/pull-requests skills/commit-messages; do
        git -C "${repo_dirs[$2]}" diff --quiet "$pinned:$top$part" "HEAD:${repo_tops[$2]}$part" 2>/dev/null ||
          return 1
      done
    }
    # One query returns every body, so gh reads again only a PR with a link
    # whose rules changed, just before its edit.
    stale="$(gh api graphql -f query='{viewer{pullRequests(states:OPEN,first:100){nodes{url body}}}}' \
        --jq '.data.viewer.pullRequests.nodes[] | .url, (.body | @base64)' |
      while IFS= read -r pr && IFS= read -r body; do
        body="$(printf '%s' "$body" | base64 -d)"
        moved=""
        for i in "${!repo_urls[@]}"; do
          [[ "$body" != *"${repo_urls[$i]}/"* ]] || rules_stand "$body" "$i" || moved=1
        done
        [ -n "$moved" ] || continue
        body="$(gh pr view "$pr" --json body --jq .body 2>/dev/null)" || { echo "sync: could not read $pr" >&2; continue; }
        new="$body"
        for i in "${!repo_urls[@]}"; do
          if rules_stand "$new" "$i"; then
            continue
          fi
          url_re="$(printf '%s' "${repo_urls[$i]}" | LC_ALL=C sed 's/[][\.*^$#+?{}|]/\\&/g')"
          new="$(printf '%s\n' "$new" | LC_ALL=C sed -E "s#${url_re}/tree/[0-9a-f]{40}#${pins[$i]}#g")"
        done
        if [ "$new" != "$body" ] && printf '%s' "$new" | gh pr edit "$pr" --body-file - > /dev/null; then
          echo "sync: re-pinned $pr" >&2
          body="$new"
        fi
        for i in "${!repo_urls[@]}"; do
          if [[ "$body" == *"${repo_urls[$i]}/"* && "$body" != *"${pins[$i]}"* ]] && ! rules_stand "$body" "$i"; then
            echo "  $pr"
            break
          fi
        done
      done)" || echo "sync: could not list the open PRs" >&2
    [ -z "$stale" ] || printf 'sync: open PRs pinned before a change to the rules a PR body follows\n%s\n' "$stale"
  fi
fi
exit "$failed"
