---
name: cachyos
description: The user's CachyOS desktop: upgrades through arch-autoupdate, AUR packages by git clone, unused packages, and Spectacle screenshots. Load at a greeting such as hi on that machine, and before running pacman -Syu or makepkg, installing or removing packages, any other sudo step, or capturing the screen there, and before any other step at a prompt that asks to power off, reboot or suspend it once the work is done.
---

# The CachyOS desktop

## Prompts synced from the Mac

The user, 2026-11-07: prompts from the M5 MacBook Air arrive as
`<word>.md` in the `claude-prompts` folder inside the Syncthing folder with ID `misc`, which on this
machine is `~/Misc/claude-prompts/`.

## Greeting

The user, 2026-12-04, on the Mac: "on cachyos it should probably do that too on hello or hi or
something like that maybe lets build that too so cachyos can process any things that hasnt been
done yet there", said after a reply found that `lights.md` waited in `mac/` with no reminder but
gm's, and that four files sent to this desktop had sat in `started/` since November and 2
December.

Claude's reading: a greeting alone on this desktop, such as hi, hello, hei or moi, runs what the
Mac sent here that no session finished. The `UserPromptSubmit` hook
`~/.claude/hooks/prompt-inbox.sh` lists those files in the context, and the session, before it
answers the greeting:

- Leaves a file that a to-do session still runs, or that another session took up at a greeting and
  still runs, and names the tmux session of a to-do session from `tmux ls`.
- Settles a file whose to-do session the hook calls stopped, one whose transcript has logged no turn
  for 30 minutes, since a session that ended its turn with a file left stays open waiting for input
  nobody types. It reads that session's pane with `tmux capture-pane -p -t <pane>`. A command
  still running there leaves the file as above. Any other pane, such as a finished turn, a dialog,
  a usage limit or a question, ends that tmux session with `tmux kill-session`, and the file runs
  as below, from where that session's transcript and report stopped; a question the pane put to
  the user goes into this session's next-step box. The user, 2026-12-09: "Done, extend hi", the
  answer to whether hi should also look into to-do runs hung for hours, asked after four files had
  sat in `started/` since 8 December with nothing reaching `done/`.
- Checks each other file against what holds now: the machine itself, `~/.claude/machine-setups.md`
  and the newer reports in `done/`. A file whose work is done another way, that a newer prompt or
  note replaced, or whose idea the user has dropped since, as the hook's lines on what they typed
  on the Mac or a `recall` search show, moves with its report to `done/`, the report ending with a
  line on why it did not run, which quotes the user's words when they dropped it.
- Runs the rest one at a time in name order, as the user's prompt, from where its report says it
  stopped, writes or extends its `<word>-report.md`, and moves both to `done/`. A model line that
  names another model is run on this session's model, which the reply says.
- Asks in the next-step box for a step that needs the user, such as a button to press or a password,
  since the user is at the desktop when they greet it, and holds a sudo step to The run below.
- Names each word in `mac/` in one line as waiting for the next prompt on the Mac, apart from one
  that is work for the user's employer, as `~/.claude/on-demand/other-machine.md` keeps work
  topics off this desktop.
- Says when to type dream here for the week to end at about 99% used at the weekly reset, with the
  figures `~/.claude/skills/cachyos/dream-when.sh` prints for this machine's account, and that the
  desktop stays on from that time until the run ends, since it is shut down every evening. The
  user, 2026-12-13: "hi should tell also when to start dreaming so that we ll make it to friday
  restt". Claude's reading: the time comes from this week's own pace, which fills the week, and
  the heaviest pace of the last four weeks follows it as the later bound.

With nothing waiting, the reply says so in one line, gives the dream line and answers the greeting.

The user, 2026-12-16: "could a new prompt of the day just spawn another session always that does
the hi things? or maybe like always at every prompt check theres no tasks in hi? is that heavy?",
then "Yes, build a", the answer to whether the day's first prompt should check the folder and start
a session only when something waits. The day's first prompt typed on this desktop that is no
greeting, in any session but a to-do session, gets the same check from the hook, and a greeting
counts as that day's check too; a task notification, a peer session's message and a session's
opening prompt from another session do not. When a file waits that no to-do session runs, the session starts a session
titled hi inbox whose prompt is hi, as the hook's context says, links it in one line of its reply
and answers its own prompt. Every later prompt typed there, in a session the hook has not told of
a waiting file yet, gets the files that no session runs offered in its reply's next-step box, and
on the yes the session starts that same hi inbox session: "holdup why didnt you propose the
opencode prompt" [2026-12-21]. With nothing waiting, or nothing this session has not heard of, the
hook adds nothing and the reply says nothing of the folder.

## Upgrades on the Arch (CachyOS) machine

The user, 2026-10-23: "always on my arch setup do that before telling me to pacman syu", where
"that" is checking whether the upgrade breaks the current system "by reading news, source etc and
everything that might break on my machine".

The user, 2026-12-06: "surely we can make a deterministic automatic updater that checks the news and
gives some confidence level and then auto updates for me?", and "lets move away from paru to just
regular git clones like arch suggests".

arch-autoupdate does that vetting with fixed rules on its own: 15 minutes after every boot and every
6 hours it scores the pending upgrade, stages a pass for systemd's offline-update mode at the next
boot, updates the Flatpaks and builds AUR updates from git clones. Its entry in
`~/.claude/machine-setups.md` and
`~/Projects/arch-desktop/src/arch-autoupdate/docs/how-it-works.md` say how.

- At a request to upgrade, or before any step that would run `pacman -Syu`, run
  `arch-autoupdate check` (a dry run without root) and report its score, verdict, holds and notes
  as the vetting. Add what fixed rules leave to a reader: read each news item and bug report it
  names and say whether it applies here, and read the diff a held AUR package names.
- The upgrade goes through it: `update` runs the check at once and stages a pass for the next boot.
  A session runs `pacman -Syu` itself only when the user asks for the upgrade now, and then also
  covers the list below in that reply.
- A hold that needs the user prints a line in each new terminal, and the first terminal after an
  install or Flatpak update lists what changed. When a hold waits, or that list has a .pacnew file,
  a pacman warning or a failure, the terminal names `update claude`, which starts Claude Code with
  the status, the holds and the list: the user, 2026-12-07, "updater should also probably tell me
  to escalate to claude for harder thigns met a upgrade". The session that settles a hold puts
  `arch-autoupdate ack <id>` or `arch-autoupdate aur-approve <base>` into the sudo script of The
  run.
- No paru: an AUR package is installed from `git clone https://aur.archlinux.org/<name>.git`, its
  PKGBUILD and other files read, then `makepkg -si`, and arch-autoupdate updates it from then on.

What the vetting covers, by arch-autoupdate's rules or by hand:

- Arch news, and CachyOS news while `pacman.conf` has a CachyOS repo, since the last full upgrade
  in `/var/log/pacman.log`, not only the unread items.
- The whole `checkupdates` list: kernel and NVIDIA driver and modules moving together, mesa,
  glibc, systemd, the bootloader, Plasma and Qt, and soname or major version bumps such as python,
  icu, boost or openssl.
- Foreign packages from `pacman -Qm` and DKMS modules that link against or build for something
  the upgrade changes.
- Existing `.pacnew` files, free space on `/` and the ESP, and whether a btrfs snapshot is taken
  before the transaction.
- Known upstream regressions for the large version jumps in the list.

When something is risky, say what to do about it, such as hold a package, rebuild one or take a
snapshot, rather than running the bare upgrade command.

### Packages to remove

The user, 2026-11-11: "in my update requests could you also ask me if i should remove some packages
from flatpak, aur, or repos that i dont actually use and are just taking space and time when
upgrading and secruity".

Claude's reading: every reply that vets an upgrade also lists the packages that look unused, below
the vetting result, and asks which to remove. Nothing is removed before the user answers, and the
removals picked go into the script of The run below.

- Orphans: `pacman -Qdtq`, with what `pacman -Rsp $(pacman -Qdtq)` would take along and its size.
- Explicit leaves (`pacman -Qetq`) and AUR packages (`pacman -Qmq`) with no sign of use. `/` is
  mounted noatime, so the signs are: the last launch of the package's `.desktop` files and its
  name as opening agent in KDE's `~/.local/share/kactivitymanagerd/resources/database` (table
  ResourceScoreCache, history from 2026-04-04), the last use of its `/usr/bin` names in
  `~/.local/share/fish/fish_history` (2026-04-04 to 2026-12-06) and `~/.bash_history` (from 2026-12-06), commands Claude ran in transcripts whose cwd
  is under `~`, running processes, and enabled units. A service shows in none of the
  first three, such as EasyEffects in service mode.
- Flatpak apps by the newest file under `~/.var/app/<id>`, and runtimes and extensions no installed
  app uses, such as GL.nvidia for an old driver, which `flatpak uninstall --unused` removes. It
  keeps what `flatpak pin` lists, such as a GL.nvidia extension installed by hand, which needs
  `flatpak pin --remove` first.
- The pacman package cache needs no step: paccache.timer trims it weekly since 2026-11-11.
- Each candidate stands with its size from a `pacman -Rsp` dry run and its last use. Before a
  removal with `-s`, check what the dry run takes along: a file pacman does not own may need it,
  such as `~/.local/bin/ccminer` linking `/opt/cuda/lib64/libcudart.so.13` from cuda, which is
  installed only as a dependency of gpu-burn-git, and a dependency such as systemd-resolvconf, which
  netctl pulls in, may serve other programs, and a Python library may serve a script pacman does
  not own: the skills under `~/.claude` import lxml, yaml and typing_extensions, so python-lxml,
  python-yaml and python-typing_extensions stay. Such a package is kept or marked with
  `pacman -D --asexplicit` in the same step.
- A removal runs each package's `pre_remove` and `post_remove`, which no dry run on a throwaway
  database runs or shows, so before the script is written, read every removed package's
  `/var/lib/pacman/local/<name>-<version>/install`. A scriptlet that deletes data or config, such as
  one running `snapper delete-config`, which deletes every snapshot of that config, keeps its
  package out of the plain removal: the script removes it alone with `--noscriptlet`, does by hand
  the steps of the scriptlet worth keeping, such as stopping a timer, and checks after the
  transaction that the snapshot taken before it is still in `snapper list` before a reply calls it
  a way back.
- What a setup in `~/.claude/machine-setups.md` or `~/.claude/CLAUDE.md` relies on stays, such as
  google-chrome (AUR) for Claude in Chrome and libreoffice-still for PDF conversion, as does the
  base system: kernels, firmware, drivers and Plasma.
- Every package a removal takes, those `-s` takes along included, has each of its files under
  `/usr/bin` grepped for in `~/.config/systemd/user`, `~/.config/autostart`, `~/.local/bin` and
  `/etc/systemd`, and a hit keeps the package or repoints what names it in the same script.
- A package whose icon or `.desktop` file the desktop's own settings name is in use, whatever its
  launch count: grep `~/.config` for the name of each icon it owns under `/usr/share/icons` and
  `/usr/share/pixmaps` and for each `.desktop` file it ships, which covers the panel's menu button,
  pinned launchers and Kickoff favourites. On 2026-11-11 the cleanup removed cachyos-hello, unused
  by its launch count, and the menu button on every panel lost its icon `org.cachyos.hello` and
  showed a blank page. Such a package stays, or its step first repoints the setting, as the menu
  icon now uses Kickoff's default `start-here-kde-symbolic` from breeze-icons.
- A package can set the desktop's look with no file of the user's naming it: a file in `/etc/xdg`,
  a folder that a script in `/etc/xdg/plasma-workspace/env` adds to `XDG_CONFIG_DIRS`, or a global
  theme whose `contents/defaults` Plasma copies into `~/.config/kdedefaults`. Before such a package
  goes, list its files with `bsdtar -tf` on its file in the pacman cache, read each key they set
  with `bsdtar -xOf`, and read the value the session uses now with `kreadconfig6`. The step writes
  each value that the user's own file in `~/.config` lacks into that file with `kwriteconfig6`, and
  points `LookAndFeelPackage` in `kdeglobals` at a global theme that stays, such as
  `org.kde.breezedark.desktop`. After the next login, `kreadconfig6` and a screenshot show the same
  look.
- A package the user says to keep goes into the list below with the date, and no later reply asks
  about it again.

Kept at the user's word:

- whipper, libburn (cdrskin) and cmatrix, 2026-11-11: "dont remove whipper cdrskin, cmatrix".
- code, obs-studio, kdenlive, stress, gpu-burn-git and the Flatpaks Nicotine+, 86Box, PCSX2 and
  melonDS, 2026-11-11: from the group of apps last used months ago the user said "remove qobuz"
  alone. Claude's reading: the rest of that group stays.
- protontricks and xorg-server-xvfb, 2026-12-17: "Yes, option a", the pick that removed 16 orphans
  and kept these two, which sessions use for Proton prefixes and off-screen game runs. jq, which
  `~/.claude`'s hooks run, was marked explicit in the same step.

### The run

The user, 2026-11-14: "next time just spawn terminal pane and ask for my sudo once and you do the
rest". The user, 2026-11-22: "your step1 timed out. you should probably ask me next time before you
put a sudo request on", said after a sudo prompt for removing Proton Mail Bridge sat unanswered
in a Terminal tab while the user was away from it.

Claude's reading: after the vetting and the user's picks, the session writes one script with every
sudo step of the task, for an upgrade, an install, a removal or any other root step: any snapshot
and config edits, the transaction, the removals picked and the checks that need root. It then asks
in the next-step box whether the user is ready for the sudo prompt, and only on their yes starts
`sudo bash` on it in a Terminal tab and shows the pane, as `~/.claude/CLAUDE.md` says. While
`~/.claude/machine-setups.md` does not name `/etc/sudoers.d/passwd-timeout`, the script first writes
`Defaults passwd_timeout=0` to a temporary file, checks it with `visudo -cf` and installs it under
that name, owned by root with mode 440, so that a sudo prompt waits with no time limit, and the
session then records it in `machine-setups.md`. A second script is only for what the first one's
result brings up, such as a failed step. With `makepkg`, which refuses to run as root, the script
runs under `bash` as the user, with `sudo` on its root steps.

## Screenshots of the CachyOS desktop

Spectacle is single-instance. On 2026-11-11 a session ran `spectacle -b -n -f -o <file>` to check a
panel fix while the user had a Spectacle window open with an unsaved capture: the open instance took
the new capture, saved it to the session's file and quit, and the user's unsaved capture was gone.

Before a session captures the screen with Spectacle, it runs `pgrep -x spectacle`. While Spectacle
runs, the session takes no capture with it and checks its change another way, such as reading the
setting back, or asks the user for a screenshot.

`spectacle -a` captures the window in focus, which while the user works is their own app, never
the Claude window: on 2026-12-19 a capture meant for the session sidebar caught a private chat. A
session checks the Claude app through the app's own tools, such as `list_sessions` for titles, and
captures only a window or region it has made sure shows nothing else, or asks the user for a
screenshot. A capture that caught another app is deleted unread.

## Files that hold keys

On 2026-11-25 the session that ran `rustdesk-host.md` read RustDesk.toml through a redaction that
hid only the first line of each value, and the numbers of RustDesk's device key pair went into its
transcript, which Syncthing carries to the Mac.

A session reads a config file that may hold a key, token or password by its key names alone, such
as with `grep -o '^[A-Za-z_-]* ='`, and tests a secret value without printing it, such as with
`grep -c "^password = ''$"` for an empty RustDesk password.

Logs can hold secrets too: on 2026-11-28 the session that ran `rustdesk-config.md` printed every
line of RustDesk's main log with `cut -c1-200`, and one line held the code of a RustDesk account
sign-in. A session reads a log by grepping for the event lines its step needs, such as connection,
rendezvous and error lines, and never prints the whole log or every line of it.

## Power-off once the work is done

The user, 2026-11-25: "well this is just dissapointing. you were supposed to poweroff. now im home
already. fix for future". The prompt at 06:53 had asked for a power-off once the work was done; at
07:06 a command that rewrote a commit stopped for the user's approval, and the session waited on it
until the user approved it at 15:30, home again, with the desktop still on.

- At a prompt that asks for a power-off once the work is done, the turn's first tool call starts
  `systemd-run --user --unit=claude-poweroff --collect
  ~/.claude/skills/cachyos/poweroff-when-idle.sh <minutes>` outside the sandbox, which blocks the
  user bus. It turns off at once every Hue light the bridge reports on and reachable, the strip and
  the bedroom ceiling light alike, then powers off once every Claude Code session on this desktop,
  the one that started it included, has ended its turn and its background work, and logs each
  light and each session it waits for to the user journal under that unit. The user, 2026-12-22:
  "yeah no im not too sure if you waited enough when i said poweroff for the sessions. also when i
  say poweroff you can already shut down lights as you wait for the sessions to end their turns",
  then "both if either is on", the answer to whether poweroff turns off only the strip or the
  bedroom ceiling light too. Claude's reading: a light the bridge reports on but unreachable, such
  as one switched off at the wall, gets nothing, since the bridge cannot reach it. The unit runs
  outside the session, so a permission prompt, a usage limit or a hung command cannot keep the
  machine on past the minutes, which cap the wait: the time the work should take plus a margin, 60
  when the prompt names no time. A session busy with no change for 15 minutes, such as one held by
  an approval prompt, counts as stopped. When `systemctl --user is-active claude-poweroff` says it
  runs already, as after poweroff in another session, the session leaves it. A session still working
  as the cap nears runs `systemctl --user stop claude-poweroff` and starts the unit again with more
  minutes.
- The word poweroff asks for this, alone or beside other words, in a prompt or in a message sent
  mid-turn: the user, 2026-11-29: "poweroff means poweroff when youre done with your turn.
  poweroff", sent while a session was still working on another task. Claude's reading: the session
  finishes that turn's work, then powers off as below, without asking.
- Once poweroff is asked, the session runs no step that can stop for the user's approval in its
  permission mode, such as creating or publishing a repository, a push to a new remote, a rewrite
  of a pushed commit, a force push, a `git config` change, an edit outside the project or a browser
  step. It finishes the rest, powers off, and its closing reply names each step it left for the
  next prompt. The user, 2026-11-30: "bro you again stoped to ask something when i said poweroff",
  after a session went on past "poweroff" to a `git config` change and `gh repo create --public`.
- Poweroff also archives the session: the user, 2026-12-16: "and from here on out archive this
  session if i say poweroff". Once `handoff.md` holds what a later session needs for any work this
  one leaves open, as the archive rule in `~/.claude/CLAUDE.md` says, the session archives itself:
  the unit started at the first call runs outside the session, which archiving stops, and counts
  this session done once its process ends. Its last message holds the closing reply and then its
  last call, `archive_session` with `self`, since the conversation ends at that call's result. A
  wrap-up call, when the turn has one, comes before the archive, so its question shows: the user,
  2026-12-02: "why no ctrl enter question prompt?", after a session put its question in the
  next-step box, then started the power-off, and the box showed no question.
- Claude's reading: a prompt saying the user is back at the machine ends the ask, so the session
  runs `~/.claude/skills/cachyos/poweroff-when-idle.sh back` outside the sandbox, which stops the
  unit and turns back on each light the unit turned off, and powers nothing off.
- A reboot waits the same way, with `reboot` after the minutes, and leaves the lights as they are.
  For a suspend, the session arms `~/.claude/skills/cachyos/poweroff-after.sh <minutes> suspend`
  with the Bash tool's `run_in_background`.
- What holds a shutdown here, read from Plasma 6.8.2's KWin and the Claude app's code on
  2026-12-06: Plasma's Shut Down closes every window first, and KWin lists the apps that did not
  close and logs out anyway after 2 minutes, or at once on its Log Out Anyway button. The Claude
  app refuses its own quit while a session counts as working, and a session with Remote Control on
  counts as working while it waits on an approval prompt. `systemctl poweroff`, which
  `poweroff-after.sh` runs, closes no windows, and systemd ends the app 10 s after its stop signal.
  A reply about a shutdown that waits on an app gives that 2-minute limit, never calls it a hang.

## Placing a window

The user, 2026-11-30: "nope its in the middle now", after a KWin script that moved the Claude
window in its windowAdded handler, tested only on stand-in windows, left it centred on the middle
screen at login.

- A window that should open at a set place gets a KWin window rule whose position is Apply
  Initially, which KWin uses when it first places the window, never a KWin script that moves the
  window once it is mapped.
- Plasma 6.8's KWin reads every group in `~/.config/kwinrulesrc` as a rule and rewrites the file on
  each reload, so a rule is switched off by deleting its keys. A script writes no Apply Now rule:
  KWin saves the file again on its own a moment later, and on 2026-11-30 that save raced
  `kwriteconfig6` and left a rule that matched every window.
- A placement is tested on a new window of the app, asked about first since it opens a window: a
  window already open shows only that the rule matches it.
