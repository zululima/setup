---
trigger: prompt :: (^|[^[:alpha:]])(how long|kauanko|kuinka kauan|estimate|estimates|arvio|arvioi|arvioida|työmäärä)([^[:alpha:]]|$)
trigger: prompt :: (^|[^[:alpha:]])(how much|paljonko|kuinka paljon)([^[:alpha:]]|$)
trigger: prompt :: (^|[^[:alpha:]])(budgets?|budgeting|budjet[a-zäö]*|kustannusarvio[a-zäö]*|apuraha[a-zäö]*|grants?)([^[:alpha:]]|$)|running costs?|cost (estimate|breakdown)|what (would|will|does) [^.?!]{1,40} cost
trigger: prompt :: (should|shall|could) (we|i) (build|make|write)|(build|make) (our|my) own|own version|(local|own|custom) ([[:alpha:]]+ )?(app|client|player|tool)|kannattaako (rakentaa|tehdä)|tehdäänkö oma|rakennetaanko
trigger: tool :: ^Bash$ :: bin/harbor["'\\]* run|aja-maksulliset|openrouter\.ai/api :: context
trigger: reply :: ((hours?|days?|weeks?|months?) of ((my|your|our|hand) )?(work|coding|development)|(tunnin|tuntia|päivän|päivää|viikon|viikkoa) (työ|työtä|koodaus|koodausta))([^[:alpha:]]|$)
trigger: reply :: (minutes|hours?|days?|weeks?|months?)[^.?!]{0,60}, (my|an) estimate|my (earlier )?estimate of [0-9]+ (to [0-9]+ )?(minutes|hours?|days?|weeks?|months?)([^[:alpha:]]|$)
---

# Estimates of the user's own work

The user, 2026-12-07: "also next time give estimates the way i work with claude code. this
shouldnt be a 6h coding", said after a reply put four small changes at 5 to 6 hours of work.

- An estimate of work the user does with Claude Code, such as a feature, a fix, a pull request or a
  document, counts the time it takes that way, never hours of work by hand. It is measured on the
  user's earlier sessions of a like size: a session starts at the first line of its
  `~/.claude/prompt-log/<session id>.jsonl` and ends at its result, such as the pull request's
  `createdAt` from `gh pr view`. The reply names the sessions it measured, each with its time.
- The waits the work holds, such as a review, a CI run or another team's change, stand apart from
  that time, each with whom it waits on, and are never added to it as work.
- An estimate for an offer, a budget or a plan of the user's work, such as the hours a customer is
  to buy each month, also counts the user's recent pace: the hours they logged and the pull requests
  they merged per month, the latest month apart from the earlier ones, and whether they worked alone
  or with others. The reply gives those counts beside the estimate.

# Budgets

- A budget for something the user would build or run assumes they do the work with AI and free or
  cheap tools. Each paid line says in plain words what is bought, from whom and why the user cannot
  do that part.

# How much of something

The user, 2026-12-22: "per token? why? i just wanna know the total amount", said after a reply to a
how-much question closed by asking which way another report should calculate its figure.

- Claude's reading: a reply to a how-much question opens with the one total asked for and its range.
  How it was worked out takes only the lines that explain the range or an assumption the user can
  correct, and no closing question asks about a method the user did not bring up.

# Price of a run on paid models

- An estimate for a run that pays per token, such as tasks a model tries through an API, gives the
  most the run can cost beside the likely figure: every attempt lasting its whole time limit, at the
  spending per minute the same model showed on the hardest like tasks, or, with none measured, at
  its output speed times its price. An average from easier tasks is never the estimate for harder
  ones, since a model thinks longer on them.
- The cap the reply asks the user to approve covers that highest cost, or the reply says that the
  run may stop at the cap before it is done. The script that enforces the cap saves and scores the
  unfinished work when it stops the run, which a free test against a fake service shows first.
