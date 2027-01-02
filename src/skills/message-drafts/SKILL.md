---
name: message-drafts
description: Drafts the user sends outside Slack: Signal messages, notes for Standard Notes, emails and social media posts, with their line and length limits. Load before drafting a Signal message, a Standard Notes note, an email or a post for LinkedIn, Instagram or Facebook.
---

# Signal, Standard Notes, email and social media drafts

For a draft, the prompts about drafts for the same app or recipient carry over a format settled in
another session, such as a line width.

- Signal drafts: every line is a complete statement of at most 40 characters, never a sentence
  carried onto the next line, each URL on a line of its own, and the whole message under 800
  characters. On a 6.1-inch iPhone the bubble holds about 46 to 51 characters a line, so a
  sentence broken across lines leaves stubs that look like wrapping, and Signal folds a message
  behind "Read more" at character 800. Each sentence ends with its full stop or question mark, also
  at the end of a line, since a line break alone does not show where the next sentence starts.
  The whole message is in lowercase, names and the first word of a sentence included, apart from a
  URL, whose letters stay as they are. The items of a list each open with `- ` under a line that
  ends with a colon. An item that is a phrase takes no end mark, nor does a URL's line, where one
  could break the link. The message opens with its subject: no greeting, and no sentence on the
  work behind it, such as that the user looked something up.
- Standard Notes on a phone: a note fits on one screen with no scrolling. On a 6.1-inch iPhone 52
  to 57 characters fit on a line and 32 lines on the screen. Keep a note to about 30 lines of at
  most 40 characters, each a complete statement, with a short cue after a comma on the line it
  belongs to instead of columns padded with spaces, which a proportional font cannot line up.
- Emails drafted for the user are short, with no bullet lists and no parallel series, such as
  three clauses or sentences of the same shape, since those read as AI-written.
- An email drafted for the user, in chat or in Gmail, ends with their Gmail signature, copied from
  their newest sent email that starts a thread and read with `get_thread`, since a reply may end
  with a shorter sign-off. No closing phrase or name of the session's own stands above it, and
  the signature is copied as it is, its company form included.
- Every email the user sends is plain text, whatever the mail client, so a session switches each
  email it drafts in a client, or sends, to plain text before the client saves or sends it. Proton
  Mail's composer has Plain text in its More options menu, the three dots in its bottom bar. In
  Gmail, `create_draft` stores an HTML part even from `body` alone and turns a bare address, such as a domain, into a Google
  redirect address in the text, so the session gives `htmlBody` with each link as an `a` element
  whose text is the address, opens the draft in Claude in Chrome and turns on Plain text mode in
  the compose window's More options menu, which saves the draft as plain text with each link's
  text. `get_draft` with `FULL_CONTENT` then shows no `htmlBody`. `create_draft` with
  `includeSignature` can append nothing, so the session copies the signature into the body itself
  and reads the draft back with `get_draft`. A draft the user has edited in Gmail is the base for
  every later change: the session reads it with `get_draft` first and keeps their edits.
- An email is the session's to send, in the user's own mail in Claude in Chrome, never blocks for
  the user to paste. The reply that gives a draft shows the sender, the recipient, the subject and
  the whole text, and its closing question asks whether the session sends it. On the user's yes the
  session writes it in the mail client's composer, reads those four back there and sends it, and the
  user takes only a sign-in. An email the user wants to send themselves waits in the composer as a
  saved draft.
- Social media posts, such as a company's post on LinkedIn, Instagram and Facebook: the post text
  is at most 80 characters in all, counted with `len()` in Python before the draft is shown, and
  what does not fit goes into the picture or is left out, never into a longer text. The limit
  holds on every network and for every version of a post.
