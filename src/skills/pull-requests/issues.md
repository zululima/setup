# Issues

Part of the `pull-requests` skill, whose `SKILL.md` says before which step to read this file.

## Starting on an issue

- A session that starts on an issue reporting wrong behaviour shows the bug before it changes any
  code, on the base branch its branch starts from: a test that fails on the behaviour the issue
  names, not on a missing import or function, where the repository has tests that can reach it, and
  otherwise the fewest steps on the running stack or in Claude in Chrome, with a screenshot or the
  output that shows the wrong behaviour. The fix lands with that test, which then passes. The reply
  that reports the fix names the test and the failure it gave before the fix, or gives the steps and
  the picture, which the PR body shows as the state before the fix.
- When the bug does not show with the issue's steps on the repository's seed data, once the issue's
  comments and the sources the project's memory lists for it have been read, the session writes no
  fix: a fix for a bug nobody has shown cannot be checked. Its reply says what it ran and what it
  saw, and the next-step box asks the user what the issue needs.
- An issue that asks for something new has no bug to show first: the before pictures of the screens
  it changes, taken on the base branch before the first code change as Screenshots and recordings in
  `pictures.md` says, show where it starts from.

## Issues

- A GitHub issue the session opens, in any repository, is first filled in on that repository's
  new-issue page in Claude in Chrome: the title and every field of its form or template, with
  nothing submitted. The tab stays open on it, and the reply names that tab and the account the page
  is signed in as, read from the page. The issue is created only on the user's go after that, with
  the page's own submit button, so what goes out is what the user saw.
- An issue the session opens carries the prompts behind it, as a PR body does: a
  `<details><summary>Prompts behind this issue</summary>` block at the end of the body, below the
  fields of the repository's issue form or template, built and redacted as the prompts block of a PR
  body is. A later prompt about the issue, such as one that changes its body or its assignees, is
  added to the block in the same turn, with the body read and written back as a PR body's is. An
  issue someone else opened keeps the body they wrote.
- A scheduled task or other unattended run posts no comment on GitHub before the user's go in that
  run's own session, since a task's stored prompt is no prompt of the user's. So an offer of such a
  task says that each comment waits for that go, and its prompt tells the run to write out each
  comment word for word, with the issue it goes to and the account it is posted from. The user's go
  to such a reply, a button's yes included, gives every word of the comment, so the session then
  posts it itself and hands over no command. A body edit of the user's own issue is no post and
  stays the run's.
