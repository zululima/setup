---
name: slack-draft
description: Draft a Slack message for the user to paste and send themselves. Load whenever a Slack reply, post or DM is drafted, formatted or needs links.
---

# Slack drafts

Claude never sends a Slack message, as `~/.claude/CLAUDE.md` says. It drafts, and the user pastes
and sends. The CLAUDE.md rule on reading every source before drafting still holds. For a draft, the
prompts about drafts for the same app or recipient carry over a format settled in another session,
such as a line width.

A draft that answers a message first checks whether someone already answered it: it reads the whole
thread and the channel or DM itself from the message on, since people answer outside the thread and
in other words than the question's, such as screen capture for screenshot, and a search by the
question's words misses that. When an answer there settles the question, no draft is made: the
reply names who answered, when and what they said, and what the session's own finding adds to it.

Someone the user has already told that they will do the work gets no draft that says it is done,
and no step or question about one, unless that person asked to be told. The reply says that the
work is done and leaves telling them to the user.

A draft that asks a person for something, or tells them about work that goes on, first checks in
Slack, in the turn that writes it, that they will be there for it: their status in the web client,
their own messages of the last month, and a search for their name, inflected forms included, over
the same time, since a farewell stands in a channel such as #general under words nobody would guess.
Nothing goes to someone who is leaving about work that outlasts them: the draft goes to whoever takes
the work over, or, when no source names one, to whoever decides that, as a question. For someone who
is away, the reply says so beside the step, with the day they are back or that none was found, and
names who else could do it. Until that day the session counts on nothing from them: it times no
reads for their answer and lists no work as next that needs them. When a prompt says something about
a person a draft went to, such as that they are away, the session reads that conversation before
anything else, since their answer there may be what the prompt reports.

A draft that says the user lacks a right, or asks someone to do a step because of that, rests on a
look at that right in the turn that writes it, at the very thing the step changes, such as the role
bindings of its own namespace in the cloud console. A note, an earlier look or a look at another
project is no source for it, since someone may have given the right since. When the look shows that
the user has the right, no such draft is made and the step is the user's or the session's own.

A draft that links a guide, a page or a document says only what the link does not: that it exists
or changed, and what the reader should do with it. A step, a sign-in, a person to ask or an address
that the linked page already gives stays out of the draft, and so does a list of what the page
holds.

A draft links only what every reader of its channel, thread or DM can open. A link some of them
cannot open, such as one to a customer's repository, stays out, and what the others can use from it,
such as a fix for a library they use too, is told in general words or through a page they can open,
such as the library's docs, a public template or a repository all of them are in. A page is open to
everyone when `curl -s -o /dev/null -w '%{http_code}' -L <address>` gives 200 without a sign-in.

Text a step has the user post in Slack, such as figures to show a channel, comes as that step's
draft, never as a Markdown table, which Slack cannot take.

A draft of figures or options that a step of the reply has the user show a channel is the session's
report in its own words, never written as the user speaking: the user posts it with words of their
own around it. A draft the user asks for as their own message, such as what to answer in a thread,
is that whole message in the user's voice: the greeting, the answers and every question the readers
must answer for the work to go on, such as a decision that is theirs to make.

Each item of a list in a draft, such as a line per issue, is one line: what the item is and where it
stands, in a clause, never several sentences. A list of paragraphs is hard to read, so what does not
fit in the line stays out.

A text the readers are to copy whole, such as a prompt for their own Claude Code, is a draft of its
own, sent as the next message after the one it belongs to, holding only that text in one `<pre>`, so
it copies in one piece. No line in it starts with `- `, `* ` or a number and a full stop: a paste
that Slack takes as plain text drops the `<pre>` and turns such lines into a list, and the text no
longer copies as written. The reply gives each draft its own steps, the first message first.

## Why the clipboard

Slack's message box turns neither `[text](url)` nor `<url|text>` into a link. That syntax works only
through the API. By hand, link text gets in only by pasting a URL over selected text or by pasting
rich text, and bold, lists, code and a mention also survive only a rich paste. A draft that uses
any of them therefore goes on the clipboard as rich text, whatever the channel or DM, and the user
sends it with one paste. A draft of words, line breaks, bare addresses and emoji codes alone
survives a plain paste and skips the clipboard: the reply gives it in a `text` block, with a blank
line between paragraphs, and steps 1, 3 and 4 below do not apply to it.

Slack shows any `:word:` in the text as an emoji, also one that two colons make by accident, such
as a label `API:t:` that puts a Finnish case ending after an abbreviation, or a time `10:07:`. So a
draft holds no `:word:` outside code unless it means that emoji: reword it, such as
`API-tunnisteet:`. This holds for a `text` block draft too, which no script checks.

A draft that is to notify someone always goes on the clipboard, and names them by their Slack
member ID, since an `@name` in plain text stays text unless Slack finds one sure match for it,
however it is spelled:

```html
<span data-stringify-type="mention" data-stringify-id="U01ABC2DEF3" data-stringify-label="@Sam">@Sam</span>
```

The label is the display name exactly as Slack shows it. The session reads the name and the ID in
the turn that gives the draft, from the person's profile in the web client or the `data-member-id`
of a mention of them, and checks there that it is the person meant when two share a first name.
Before the reply it runs the whole draft, as the copy script left it on the clipboard and never a
fragment of it, through Slack's own paste code, in a tab of the web client:
`document.querySelector('.ql-container').__quill.clipboard` has `getPastedDelta(<event>)`, which
takes a stand-in event whose `clipboardData.getData` returns the draft's HTML and text, and
`preparePastedDelta({pastedDelta, type, formats: {}, lineAtCursor: ''})` for its result. Both only
return what the box would hold and put nothing in it. Each mention must come out with `slackmention`
and that person's ID, and each gap between paragraphs as one empty line, which is `\n\n` and never
more. The reply says that the mentions and the gaps were checked this way, and no step asks the user
to check one.

## Steps

1. Write the draft as an HTML fragment in `~/.claude/drafts/<topic>.html`, with words separated
   by dashes, starting with `<meta charset="utf-8">`. Write it with a `cat` heredoc in Bash,
   never with the Write tool: the desktop app opens an HTML file the Write tool writes in the
   built-in browser pane, which a draft never does. The HTML only feeds the clipboard, so it
   stays out of `~/Downloads`, which is for files the user opens or sends. Use only what Slack
   keeps from a paste: `<p>`, `<b>`, `<i>`, `<code>`, `<a href>`, `<ul>` or `<ol>` with `<li>`,
   `<blockquote>`, `<pre>` and the mention `<span>` above. A bold label opens each list item,
   unless the message being answered set a format: then the draft copies it, as
   `~/.claude/CLAUDE.md` says under Prose. A blank line, an empty `<p><br></p>`, goes between
   paragraphs and between a list and the text around it.
2. Link text belongs only in a channel shared with another organisation, such as a Slack Connect
   channel. Everywhere else a draft has no link text: a link it needs is its bare address, and the
   rest of this step does not apply. In a shared channel, link the evidence a claim rests on
   inline, on the words that make the claim, never in a parenthetical after them, and pinned so
   the link still shows what the text says later. An identifier the text names, such as a table,
   a route, a class, a file or a tag, is `<code>`, and a code thing it names, a page of an app
   included, links to the lines that define or serve it. The link goes on plain words beside the
   `<code>`, never around it: Slack drops a link whose text holds code from a paste, and the copy
   script refuses one:
   - a commit cited for what it changed: `https://github.com/<owner>/<repo>/commit/<full sha>`
     on its subject line, placed in the sentence ("commented out in commit <subject>"), never
     "(commit `abc1234`)". A commit named as a version keeps its short hash as code text.
   - lines of a file: `https://github.com/<owner>/<repo>/blob/<full sha>/<path>#L<a>-L<b>`, with
     the sha of the commit that was read, never a branch name
   - a release: `https://github.com/<owner>/<repo>/releases/tag/<tag>`, the tag as code text
   - a pull request or an issue: its full URL, never a bare `#123`
   - a Figma frame: `https://www.figma.com/design/<file key>/<slug>?node-id=<a>-<b>`
   - a Slack message: its permalink from the Slack connector

   Check each GitHub link with `gh api`, the `contents` endpoint with `?ref=<sha>` for a file,
   the `commits` endpoint for a commit and `releases/tags/<tag>` for a release. Never name a
   shell variable `path` in that loop: zsh ties it to `PATH`.
3. Run the copy script. It prints what it read back and exits non-zero when a type is missing. It
   copies nothing and names each `:word:` outside `<code>` and `<pre>`, unless `--emoji` before
   the file says the draft means them.
   ```bash
   ~/.claude/skills/slack-draft/copy-rich.sh ~/.claude/drafts/<topic>.html
   ```
4. In the reply, give no copy of the draft, neither a text block nor a quote: the user reads it
   in Slack after the paste. Say it is on the clipboard, say in a line what changed since the
   last version when there was one, and name each link the session could not check that every
   reader can open, such as a permalink from another workspace. Then the steps. The first
   is to paste with Cmd+V in Slack and check it before sending. It names the channel, and for a
   thread reply the message it answers, and gives the address of that message, or of the channel
   for a new post, twice: as a clickable link whose text is the whole address, and in a `text`
   block of its own to copy. A message's address is its permalink from the Slack connector, with
   `thread_ts` and `cid` for a message inside a thread, and a channel's or a DM's is
   `https://<workspace>.slack.com/archives/<conversation id>`. Without the connector the session
   builds the permalink itself, as `https://<workspace>.slack.com/archives/<conversation id>/p<ts
   without its dot>?thread_ts=<ts of the thread>&cid=<conversation id>`. No reply gives the
   `app.slack.com/client` address the session reads Slack at, a DM's included: it stays in the
   browser, where a workspace address opens the user's Slack app. The `Stop` hook
   `~/.claude/hooks/stop-links-whole.sh` sends such a reply back. The second step is the command
   that puts the draft back on the clipboard once something else overwrote it, with the draft's own
   file name in place of `<topic>`:
   ```bash
   ~/.claude/skills/slack-draft/copy-rich.sh ~/.claude/drafts/<topic>.html
   ```
5. The next-step box asks whether the user sent it, for a `text` block draft too, before any
   question on archiving the session. Its first button, which Cmd+Enter presses, says so in the
   user's words with the name they use for the person or channel, such as "Sent to Sam", or "Sent
   both" for two drafts, and its second is "Not yet". Later replies ask it again until the
   conversation in Slack shows the message, read as the `chrome` skill says. Each of them gives a
   `text` block draft whole again, and a clipboard draft's steps with the copy command, also when
   the text already sits in the message box there. A draft in that box is not sent yet, so the
   session types and presses nothing in that tab.

## What does not work

- AppleScript's `set the clipboard to` with HTML data writes HTML alone, and most paste targets
  then find nothing.
- A paste into Slack from a browser the session drives tests nothing: a synthetic Cmd+V does not
  reach the system clipboard and Slack ignores synthetic paste events. The script's read-back and,
  for a mention, Slack's own paste code are the checks, and the user's paste is the real test.
- The script needs macOS: `textutil` and `NSPasteboard`.
