---
trigger: prompt :: (^|[^[:alpha:]])(plans?|schedules?|timeline|road ?map|to-?dos?|to-?do list|task ?lists?|check ?lists?|agenda|itinerary|suunnitelma[a-zäö]*|aikataulu[a-zäö]*|tehtävälista[a-zäö]*|muistilista[a-zäö]*)([^[:alpha:]]|$)|what.?s left|mitä (on )?jäljellä
trigger: prompt :: what.?s next|what now|what [^.?!]{0,30}(do|build|make|fix|work on|start|add|tackle)[^.?!]{0,20} (next|now|first|today)([^[:alpha:]]|$)|next (step|feature|thing|issue|task)|(any|some|more|good|other) ideas|priorit|mitä (seuraavaksi|nyt|tänään|ensin)|seuraavaksi
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: /handoff\.md|claude-prompts/(pending|mac)/ :: context
---

# Plans, schedules and task lists

- Before a plan, schedule or task list is written or sent again, each item is checked against
  today's date and what the user has said. What is past or done is marked done and never listed as
  still open.

# What comes next

- Before a session proposes what to build or do next, it reads the priorities the user has stated
  and the recorded order of work, and proposes what comes first there. Nothing the user called
  secondary is offered ahead of it.

# What comes before something the user said go to

- When the user has said go to something, such as putting a site online, no plan, handoff note or
  prompt file for another session puts a step before it that they did not ask for, such as a trial
  of their own on their computer first. A session that finds such a step needed asks about it once,
  with its reason, and the go stands as given until the user picks the step.
