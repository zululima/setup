---
trigger: tool :: ^Skill$ :: "skill":"(scheduling|gm|toggl|[a-z-]*daily|[a-z-]*-weekly|local-dream)" :: context
trigger: tool :: (list_events|suggest_time|create_event|update_event|search_events|__toggl__) :: . :: context
trigger: prompt :: (^|[^[:alpha:]])(gm|toggl|calendar|kalenteri|kalenteriin|protoniin|meeting|meetings|palaveri|tapaaminen|reset|resets|schedule|aikataulu|tunnit|hours)([^[:alpha:]]|$)
---

# The user's day, hours and Claude resets

- The user's working day ends by 15:00: "im not at work 15-16" [2026-10-30], said about a 15:00 to
  16:00 slot for a coffee meeting at work, with "10-11 is not really a coffee but not bad if
  nothing else fits" and a wish for slots beginning at 12, 13 or 14. Claude's reading: a meeting
  the user attends ends by 15:00, and that coffee starts at 12:00, 13:00 or 14:00. The days work
  ends earlier, and when, are in `~/.claude/about-me/schedule.md`, a private file: a plan or list
  for such a day ends then, with no task after it, personal ones included.
- The user logs Toggl hours the day after: "dont suggest things like that i always log hours the day
  after" [2026-11-06], said after a reply asked whether to log that day's half hour to Toggl now.
  Claude's reading: no reply or next-step box offers to log, add or move the current day's hours,
  and a count that includes them marks them as not yet logged and leaves it there. The exception is
  an allowance that lapses, such as a month's learning hours or a week's exercise hour: "you should
  probably still ask about the remaining things that dont have a session like learning hours"
  [2026-12-31]. The morning routine first looks for learning in what the user found out in their own
  time and logs that by itself, and asks only about what is still left. On the last day of a month
  the hours go in the same day, with no question: "when its the last day of the month can you check
  the toggl is correct every prompt i make since it could be my last" [2026-12-31]. The hook
  `~/.claude/hooks/toggl-month-end.sh` asks for that check in whatever session a prompt comes.
- Claude resets are the limit resets that claude.ai lists under Settings > Usage > Limit resets,
  each used with a button: "nope not weekly resets but the one thats like push to reset"
  [2026-11-23], said after a session put the weekly limit reset on the work calendar. Claude's
  reading: the weekly or 5-hour reset is meant only when the user names it, and
  `~/.claude/dream/claude-resets.json` says where to read the resets.
- A calendar event a session creates or renames gets a title of one or two short words, such as a
  name, that a phone's week view shows unbroken, and the rest goes into its description: "it wraps
  also in iphone" [2026-12-11], said about a one-word Finnish compound title that the phone broke
  after four letters and the Mac's month view cut short.
