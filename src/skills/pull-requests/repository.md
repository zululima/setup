# The repository

Part of the `pull-requests` skill, whose `SKILL.md` says before which step to read this file.

## The repository

- A repository a session creates for the user gets the visibility the user named. When they named
  none, the next-step box asks public or private before `gh repo create`, and says so when the owner
  is an organisation whose `members_can_change_repo_visibility`, as `gh api orgs/<org>` gives it, is
  false: there only an owner can change it later.
- A repository a session creates, forks or renames for the user takes a name with no capital
  letters, its words joined by dashes as in the user's own repositories, such as
  `steam-shader-tray`. A fork takes such a name in place of its parent's, with `gh repo fork
  --fork-name <name>`. Files inside keep the names their tools and readers expect, such as
  `README.md` and `LICENSE`.
- A mod, plugin, tool or setting made for one game goes into that game's own repository, such as
  `gta-iv-ps3-purist`, never into one of tools for the desktop, which keeps only what serves any
  game, such as a refresh rate per game. When the game has no repository yet, the session proposes
  one, named like the others, in the next-step box with yes as its pick, before it commits the part
  or offers to publish it anywhere else. The `PreToolUse` hook `~/.claude/hooks/own-repository.sh`
  refuses once a new part's folder in a repository that holds several tools, so this is settled
  before the first commit.
- When a change widens, narrows or shifts what a repository holds, such as another project merged
  into it or a part added or taken out that its name does not cover, the session rewrites in the
  same change everything that describes the repository to match, the README, the docs, `CLAUDE.md`
  or `AGENTS.md`, the description and the topics, and proposes a name that fits the new whole, in
  the next-step box with its pick recommended and keeping the old name the other answer. A rename
  the user picks runs `gh repo rename`, whose old address GitHub redirects, and the same turn
  renames the checkout's folder, sets its `origin` to the new address, moves the project's memory
  folder to the new folder's key, and repoints every memory note and background file that names the
  old name or path.
- Two repositories of the user's own that have come to cover the same subject are proposed for a
  merge. A session looks for such a pair before it creates a repository or adds a part to one, and
  whenever its work shows one, in the names, descriptions and READMEs of what `gh repo list <login>
  --source --no-archived` lists. The subject is the same when both serve the same app, game or
  device and one person would install both, or when they repeat the same code or facts. Being built
  alike is not enough, so two games keep a repository each. The proposal goes in the next-step box
  with yes as its pick, and names the repository that takes the other in and what both cover. On the
  yes, the bullet above on what a repository holds applies, and once the moved part is pushed and
  checked in its new place, the old repository gets the description `Moved into <owner>/<name> as
  its <folder> folder` and is archived, never deleted.
- The user's own repositories on GitHub turn off Releases, Packages and Deployments in the About
  dialog in Claude in Chrome, each one the repository has none of, and carry a few short topics, a
  word each where one does, that fit one line of the sidebar. The description is one short
  phrase that stays on one line of the repository's card on its owner's page, at most 65 characters,
  and leaves out what the README tells, such as features and platforms. About and Languages show
  without scrolling at 1440x730.
- A GitHub release, a pre-release included, goes out from a repository of the user's own only for a
  build the user calls stable, or when they ask for a release in their own words. No reply offers
  one for a build still being tested: its source is a commit on the default branch. Another computer
  with Claude Code that is to try it fetches the build from a folder in the repository that holds
  the built file beside the install steps, so the user types one line there that names those steps.
  The user carries a file by hand only to a computer that cannot fetch it.
- The user's own software, every repository of theirs and a store listing alike, takes
  AGPL-3.0-or-later for its code, in `LICENSE`, and CC BY-SA 4.0 for the rest, such as the README,
  docs and images, in `LICENSE-PROSE`, unless the user names another licence. Both files sit at the
  repository's root, where GitHub finds each and lists both licences beside the README; under `src/`
  it finds only `LICENSE`. A program built on someone else's code, such as a changed copy of a
  GPL-3.0 program, takes them too: all of the user's own code is AGPL-3.0-or-later, their changes
  inside the other authors' files included, which a line under those files' headers says. The other
  authors' code, headers and licence files stay as they are, and the README says what is under what.
  Another licence is asked about only when a licence in that code rules the AGPL out, such as
  GPL-2.0-only, with the clause that does. A reply, a question or a brief that names a licence for
  the user's software is written after reading this bullet, never from what the base uses or an
  earlier reply said. The hook that checks the root also refuses once a push to a public repository
  of the user's own, not a fork, that brings another `LICENSE` or `LICENSE-PROSE`, or a first push
  that lacks either.
- A public repository of the user's own gets a social preview image in its settings, uploaded in
  Claude in Chrome, since GitHub's own card for a link to it shows the owner's avatar: a 1280x640
  card, the size GitHub's docs recommend, of the repository's name and description, with no artwork
  the user holds no rights to. The card and what draws it sit under `src/assets/`.
- The picture at the top of a README of the user's own is always a real screenshot of the actual
  thing in use, never a drawn or generated banner: the app's window, the web page, the game with the
  mod working, or a terminal with the real log of a service that has no window. It shows what the
  repository adds, large enough to read, and no private detail, such as an account name or a home
  path. It is cropped to about 1280x400 or given a width, since a taller picture at the README's
  width pushes the text off the first screen, and it sits under `src/assets/`. A thing that cannot
  be captured yet, such as a game that only the user's account starts, gets its picture once it can,
  and no drawn one in its place.
- A repository of the user's own ships no install or uninstall script, since people install and
  remove it by asking a coding agent such as Claude Code. Its `src/installing.md` says, for people
  and agents alike, what it puts where, what it changes and how each part comes out again, with no
  step list written for an agent, and one line of the README points there. What the page describes
  is done here before it is written.
- Every public repository of the user's own, the setup repository included, keeps everything in
  `src/`, its sources, build files, resources, docs, scripts, tests, the README's pictures,
  `.gitignore`, build output and local keys alike, and its root holds only what GitHub renders or
  reads there: `README.md`, the licences, a contributing guide, a code of conduct, a security or
  support policy, `CITATION.cff`, `.gitmodules` and `.github/`, so the README shows right under a
  short file list. This holds for a repository a session starts, publishes or works in: one whose
  root holds more gets the rest moved into `src/` in a commit of its own, with every path and
  command that names it. Each path and command in the README names the files under `src/` and is run
  as written before the push. A repository whose GitHub Pages site builds from its root keeps there
  the files the site needs. A private repository, and a customer's or an employer's, keeps the
  layout its tool or team uses. A fork the user keeps as a project of their own, rather than for
  pull requests to its parent, is such a repository of their own, in this bullet and those above.
  The `PreToolUse` hook `~/.claude/hooks/root-rendered-only.sh` stops once a push that adds anything
  else at the root.
