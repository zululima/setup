---
trigger: prompt :: (^|[^[:alpha:]])(plans?|schedules?|timeline|road ?map|to-?dos?|to-?do list|task ?lists?|check ?lists?|agenda|itinerary|suunnitelma[a-zäö]*|aikataulu[a-zäö]*|tehtävälista[a-zäö]*|muistilista[a-zäö]*)([^[:alpha:]]|$)|what.?s left|mitä (on )?jäljellä
trigger: prompt :: what.?s next|what now|what [^.?!]{0,30}(do|build|make|fix|work on|start|add|tackle)[^.?!]{0,20} (next|now|first|today)([^[:alpha:]]|$)|next (step|feature|thing|issue|task)|(any|some|more|good|other) ideas|priorit|mitä (seuraavaksi|nyt|tänään|ensin)|seuraavaksi
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: /handoff\.md|claude-prompts/(pending|mac)/ :: context
---

# Plans, schedules and task lists

- Before a plan, schedule or task list is written or sent again, each item is checked against
  today's date and what the user has said. What is past or done is marked done and never listed as
  still open.

# A plan that has to change

- When a new fact rules out a plan, such as a computer that turns out to belong to an employer, the
  session first lists the goals the user has set for the work, from every earlier prompt and the
  work's `handoff.md`, such as that it runs by itself, and checks each new option against each of
  them. An option that misses one is never the new plan: the reply leaves it out, or names it with
  the goal it misses. "nah it should be more easier like [a relative] shouldnt have to do anything
  really. wireless" [2027-01-01], said after a reply put a drive to plug in and a button to tap in
  place of a backup that ran by itself. Claude's reading: a setup for someone else asks nothing of
  them after the day it is set up.
- Before a plan is dropped over something the user said, those words are read beside every earlier
  answer on the same thing. When one reading ends the plan and another keeps it, the reply asks which
  one holds before it withdraws anything or plans anew. "bro no. they have a work laptop and their
  own laptop" [2027-01-01], said after two replies took an employer's laptop for the only one, though
  the user had answered "maybe both" when asked whose laptop it was.

# What comes next

- Before a session proposes what to build or do next, it reads the priorities the user has stated
  and the recorded order of work, and proposes what comes first there. Nothing the user called
  secondary is offered ahead of it.

# What comes before something the user said go to

- When the user has said go to something, such as putting a site online, no plan, handoff note or
  prompt file for another session puts a step before it that they did not ask for, such as a trial
  of their own on their computer first. A session that finds such a step needed asks about it once,
  with its reason, and the go stands as given until the user picks the step.
