---
trigger: tool :: ^Skill$ :: "skill":"(slack-draft|message-drafts)" :: context
trigger: tool :: (slack_send_message_draft|create_draft|update_draft) :: . :: context
trigger: prompt :: draft|luonnos|vastaa|vastaus|email|sähköposti|signal|slack|viesti|reply to
---

# Drafts in the user's voice

- A draft for the user that answers a message is in that message's language, whatever the
  recipient's name: "in the future when someone asks question in englhs or lang x i should reply
  with lang x and not lang y" [2026-11-07], said after a Finnish draft answered a colleague's
  English question in a help channel. A draft that answers nothing is in Finnish when the recipient's name
  sounds Finnish or a source shows they are Finnish: "always use finnish when the recipient name
  sounds finnish or some background prove theyre finnish cuz im native as well" [2026-10-25];
  limiting that to drafts that answer nothing is Claude's reading of the newer words. A Finnish email
  opens with "Hei," and never with "Hyvä professori X" or another translation of "Dear": "in
  finnish we dont say dear professor x we say Hei," [2026-10-25]. Address the recipient as "te":
  "teitittele" [2026-10-25], said about two emails to professors after Claude used "sinä";
  applying it to other recipients the user does not know is Claude's reading. The Finnish word for a
  term from English, such as asiakasohjelma for client, is in
  `~/.claude/on-demand/finnish-words.md`, and the terms that keep their English word, such as
  placeholder, are in `~/.claude/on-demand/finnish-terms.md`.
- English Slack drafts in the user's voice drop apostrophes: "dont use ' in whos in" [2026-10-27],
  about a draft for an all-staff channel. Claude's reading: every apostrophe goes, as in dont and lets, since
  the user types that way.
- Slack drafts carry no emoji, neither a shortcode such as :tada: nor a character: "never put
  emojis in my slack drafts only emoticons i use eniweys" [2026-10-31]. The user's own Slack messages
  from October 2026 use :D, :), :3, :p, xd, <3, :/, :( and B).
- A draft that tells its readers about work done ahead of what they have agreed names that work by
  what it was for, such as a test, and says what it left unchanged for them, never in words that
  read as the agreed step itself: "kuulostaa kuumottavalta sanoa että julkaisimme tuotantoon kun
  tuosta ei ole sovittu" [2026-12-08], said about a draft for a channel shared with other
  organisations that opened with "we released to production" for a test deploy to a production
  host no name pointed at yet. Claude's reading: it holds for every draft in the user's voice, in
  any language and to any reader.
- A step that has the user send a draft names the recipient as the app it goes out in shows them,
  and gives something to find them by there, such as the words of a message they sent the user,
  never only a name or handle from another place, such as GitHub. The app rests on a source too:
  when none shows where the user and the recipient talk, the reply asks before the draft is written
  for one. Claude's own correction, 2026-12-29: "im not sure who of the members in [a] signal group
  chat is [the recipient]" and "ive spoken to [another recipient] though on signal", said after a
  reply gave one recipient's GitHub name, while an earlier prompt held their name in Signal, and
  wrote the other's draft for an app no source showed the two of them use.
- A figure Claude picked itself for a draft, such as a number of events, participants or hours, is
  called Claude's own proposal, with how it was counted, in every reply that shows it or asks the
  user to decide on it, and is marked as one in the draft until the user confirms it. "also 30
  [events]??? mitäs?" [2026-12-30], said after a reply asked whether about 30 events suited the
  user, while only the draft's own notes said that Claude had made the number up.
