---
trigger: prompt :: (^|[^[:alpha:]])(plans?|schedules?|timeline|road ?map|to-?dos?|to-?do list|task ?lists?|check ?lists?|agenda|itinerary|suunnitelma[a-zäö]*|aikataulu[a-zäö]*|tehtävälista[a-zäö]*|muistilista[a-zäö]*)([^[:alpha:]]|$)|what.?s left|mitä (on )?jäljellä
---

# Plans, schedules and task lists

- Before a plan, schedule or task list is written or sent again, each item is checked against
  today's date and what the user has said. What is past or done is marked done and never listed as
  still open.
