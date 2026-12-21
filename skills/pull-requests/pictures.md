# Pictures and videos

Part of the `pull-requests` skill, whose `SKILL.md` says before which step to read this file.

## Screenshots and recordings

- A PR of the user's that changes what a web page shows gets a narrated video of the change, a draft
  PR too, made with the installed skill that records story videos, as its `SKILL.md` says. The
  session records it, a first time or again, only once the user has pressed the first button of a
  next-step box question that offers that recording, the one Cmd+Enter presses, and never as a step
  of other work: the turn that opens the PR, and each turn after a push that changes what the video
  shows, offers it there. It gets no before and after pairs, and the PR body holds no picture but
  the video. A manual step given in chat gets a screenshot of the state it describes, so the reader
  sees what should happen before acting. Where no such skill is installed, or the change shows only
  where it cannot record, such as in a phone app, a recording comes only where motion is the point,
  or where the change is visual and the repository asks for one, in its pull request template or in
  the agent instructions it keeps in context (`AGENTS.md`, `CLAUDE.md`). A repository may keep such
  asks out of the template so the body carries only what a reviewer reads, and they bind as much
  there.
- Capture them from the local stack on fixture data with a scratch Playwright script in the
  scratchpad, on the repository's Playwright install, never a config change in the repository: one
  PNG per manual step given in chat, named after the step. A recording without the video skill is a
  WebM made with `slowMo` of about 400 ms on the browser launch and a pause of two or three seconds
  at every state a step describes, since a Playwright run at full speed is too fast to follow.
  Fixture data is what the project's own start command leaves, so capture on a stack that no end to
  end run has touched since its last clean start: specs add records the reader's stack lacks.
- The video describes what the PR changes: one chapter per change, titled with what changed, and
  none per acceptance criterion of an issue. It is narrated in the language of the PR body and
  recorded on the same freshly started stack as the screenshots. The app's UI skill, which signs in
  and moves around, goes in `~/.claude/drafts/<repository>-ui/` for every PR of that repository, and
  each PR's storyboard and video in that PR's drafts folder, never in the repository: both import
  the video skill's code, whose licence need not match the repository's. Before the upload the
  skill's own review shows no error, and its keyframes are opened with Read and checked as a picture
  is. With no transcription model, nothing checked the narration by ear, and the reply that hands
  over the PR says so.
- Each PNG holds only the part of the screen its step is about, such as the open dialog or the list
  the step changes, taken with `locator.screenshot()` or a `clip`, so it stays legible at the size a
  reply shows it. The window around that part, a dimmed backdrop, empty margins and parts the step
  does not mention are left out. A picture already taken whole is cropped to that part with `sips
  -c` and `--cropOffset` before it is uploaded.
- Open every picture with Read before it is uploaded or goes into a reply, and check that it shows
  the state its step describes and nothing a freshly started stack would not show.
- Whenever a video exists for a PR and shows what it changes, upload it to the PR in the same turn
  it is made, without asking first: a reply never ends with one waiting for a go. The pictures stay
  local. Upload the video through GitHub's own editor in Chrome, where the user is signed in: drop
  the files into the PR's comment box, copy the markdown GitHub puts there, and clear the box
  without posting. Run `~/.claude/skills/pull-requests/pane-upload.sh -C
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
- Offer the video again, as the first bullet of this section says, after every push that changes
  what it shows, the way the prompts block is refreshed, so no reviewer judges a stale picture, and
  put the new recording's URL in place of the old one.
