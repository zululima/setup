---
name: security-news
description: The list of software the user maintains, which security-news checks against security advisories at every prompt. Load when the user says what they maintain, run or no longer run, asks what is on that list or which security holes are open in their software, when a prompt brings a note from security-news, and before changing ~/.claude/security-news/watch.json.
---

# The list security-news checks

`~/.claude/hooks/security-news.sh` compares the versions of everything on the user's list with
security advisories and hands each new finding to the next prompt. The list is
`~/.claude/security-news/watch.json`, a private file: it says what can be attacked, so it goes into
no repository, and neither does a name or a version taken from it. A test, an example, a comment or
a commit message uses made-up ones, checked against the list before the commit. A program whose feed
the tool reads stands in its code and docs by name, and nothing published says that the user runs
it. The search for holes asks GitHub for the advisories of each repository that `runs` names, and
the National Vulnerability Database for the records of RustDesk and Syncthing when `runs` names
them, and sends nothing else of the list anywhere.

## The form of the list

```json
{
  "services": [
    {
      "name": "Web shop",
      "where": "production at shop.example.com on two servers, built by our own pipeline",
      "checkout": "~/Projects/web-shop",
      "branch": "main",
      "leave_out": ["docs", "old/Dockerfile"],
      "runs": {"mysql": "8.4.13", "redis": ""}
    },
    {
      "name": "Home server",
      "where": "a computer at home, open to the internet on port 443",
      "runs": {"nginx": "1.30.9", "mariadb/server": "11.4.14"}
    }
  ]
}
```

- `name` and `where` are in the user's words: what it is, where it runs and who builds it. An alert
  shows the name, and the list shows both.
- `checkout` is the folder of its source. The script fetches it every 6 hours and reads `branch` as
  the remote has it, or the remote's default branch when there is none, so a fix counts once it is
  merged. It reads the Dockerfiles, `.nvmrc`, `rust-toolchain.toml` and the like, and the lock files
  `package-lock.json`, `pnpm-lock.yaml`, `composer.lock`, `Cargo.lock` and `Package.resolved`. It
  reads no compose file, so what one runs goes in `runs`. A computer without that folder skips the
  entry.
- `only` and `leave_out` name files or folders of the checkout, for two services in one repository
  or a file that nothing builds.
- `runs` names what the checkout does not show, or shows wrongly, with the version that runs. It
  wins over the checkout. An empty version means nobody knows it.
- `node`, `php`, `rust`, `nginx`, `tailscale`, `mysql` and `aurora-mysql`, Amazon's own build of
  MySQL, have a feed. So does every project that publishes its advisories on GitHub, under the name
  of its repository, such as `mariadb/server`. One that has published none yet can still have holes,
  which then show only in its release notes. A repository that publishes for several programs with
  version numbers of their own takes one entry per program, with the package its advisories name
  after a `#`, such as `example/tools#Example Desktop`.
- `rustdesk` and `syncthing` are read from the public CVE records, since their repositories publish
  few advisories or none. Some records name the last version known to have a hole and no fixed one.
  The list names them beside a newer version, which may be open to them or not: before a reply calls
  one open or fixed, read what the project and the finder wrote about it. Records about another
  program of the same project, such as RustDesk's paid server, are left out.
- Any other name in `runs`, such as `redis`, gets only the Hacker News stories of 20 points or more
  that name it beside a security word. Before a reply says that a program has no feed, look for its
  security page and its repository's advisories, and add the feed when there is one.
- Oracle names the last MySQL version that has a hole, never the fixed one, and only for the release
  lines it still supports. An older line shows the holes found while it was supported, and the
  report says so.

## Changing it

- When the user says what they maintain, write it at once, in their words. Read the checkout for
  what it can show and ask only for what it cannot, such as the version production runs.
- The version in `runs` of a program that updates by itself, such as one on the user's own computers,
  goes stale. Before a reply names a hole in it, read the installed version on each computer and
  write it into the list.
- An entry stays until the user says that they no longer maintain it. A repository with no commits
  lately, or one the user has not named, is no reason to remove or add an entry: name it and ask.
- A first list comes from the checkouts under `~/Projects` with commits of the user's, their deploy
  settings and what earlier sessions noted. Forks and other people's projects stay off it. The reply
  writes the whole list out for the user to correct.
- After a change, run `~/.claude/hooks/security-news.sh --fetch` and then
  `~/.claude/hooks/security-news.sh`, outside the sandbox, since both use git over SSH and the
  script's cache. The second prints, per entry, the versions it found, what it could not read and
  each open hole. The reply says what now is checked and names what is not.

## Answering from it

- A note that a prompt brings is named after the answer to that prompt, whatever the prompt is
  about: what the hole is, the version that fixes it, and which service has it. The next-step box of
  that reply then asks whether to fix the holes in a session of their own, as in "Shall I fix the 2
  holes in the web shop in a new session?" with that session's model and effort named as the
  `models` skill says, and with the yes first, so that Cmd+Enter starts it, also for packages only
  development uses. A question whether to archive the session or what to do next gives way to this
  one.
- The question covers each hole of the note that has a fixed version and is in what the user or
  their team builds, one that "may affect" a service, which a new build closes, and the counts of a
  first check included. It leaves out a hole with no fixed version, which the script shows again
  once there is one, a service that someone else builds, whose builder the reply names instead, and
  a Hacker News story. When that leaves nothing, the reply asks nothing about the note.
- Only a question that the work the user asked for waits on goes before it, and none while a hole is
  open to attack where it runs. When one does, the reply leaves the items out and the session runs
  `~/.claude/hooks/security-news.sh --later <id>`, with the id the note gives and outside the
  sandbox, which brings them to a prompt typed an hour later or more, in any session.
- Before the question the session reads what requires each package, and the reply says when the fix
  takes more than an update of the lock file, such as an override or a new major version. The number
  of holes with a fixed version is the script's count less the ones it gives "with no fixed version
  yet", and the reply names the packages of those. On a no the overview still lists the holes and no
  reply asks about them again.
- A session that fixes holes calls one held back by another package, such as a framework that pins
  the old version, only after it raised the package past the pin, with an override or a small adapter
  for names that changed, and the build or the tests failed with it. The reply and the commit then
  name that failure. A version range or a pin alone shows only what the other package asks for, never
  what it works with, and a hole nobody tried to close is open work.
- On the yes the fix runs in a new session, never in the one that asked, whatever that one is about
  and however small the fix is. The turn the yes opens starts it as the `models` skill says, with
  `start_session`, "user_asked", `context` "fresh", `cwd` the entry's `checkout` and a title that
  names the fix, one session for each checkout with holes. It has seen nothing of this
  conversation, so its brief gives the question and the user's answer word for word, each hole with
  its link, its package and the version that fixes it, what requires the package and what the
  session already ruled out. The brief has it make the fix with the lowest version that closes every
  hole named, test it and take it to a pull request as `~/.claude/CLAUDE.md` says. The session that
  asked moves to no other folder, keeps the title of its own work and links the new one.
- "May affect" means that the Dockerfile names a line of versions, such as `node:24`, and not one
  version, so only the date of the last build tells. Say so, and who can check it.
- A hole in a package says that the version is open to it, not that the service can be attacked
  through it. Before calling one urgent or harmless, read the advisory and how the code uses the
  package.
- "Only for development" means that the lock file installs the package for building and testing
  alone.
