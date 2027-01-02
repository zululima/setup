---
trigger: prompt :: (something|what).{0,4} wrong|slow|laggy|lagging|stutter|skipping|crackl|(^|[^[:alpha:]])(again|stuck|broken|broke|wtf|fix|fixed|taas|rikki|jumissa|korjaa)([^[:alpha:]]|$)|(does ?n.?t|do ?n.?t|did ?n.?t|not|is ?n.?t) work|won.?t (start|open|stop|turn)|ei (toimi|aukea|käynnisty)|(comes?|came|coming|is|are) back|get rid of|uninstall|(^|[^[:alpha:]])(remove|disable|eroon)([^[:alpha:]]|$)
trigger: prompt :: (^|[^[:alpha:]])(crash(ed|es|ing)?|froze|frozen|freez(e|es|ing)|hung|kaatu[[:alpha:]]*|jääty[[:alpha:]]*)([^[:alpha:]]|$)
trigger: prompt :: caused by|the (cause|reason) (is|was)|(i think|probably|maybe) (it.?s |that.?s |its )?because|johtuu|syy on
trigger: prompt :: (^|[^[:alpha:]])(stall(s|ed|ing)?|(switch|swap|change|move)[^.?!]{0,40} (server|mirror|driver|proxy|dns|setting)s?)([^[:alpha:]]|$)
trigger: tool :: ^Bash$ :: defaults write|kwriteconfig6|gsettings set|sysadminctl|spctl|csrutil|launchctl (bootout|disable|remove|unload)|systemctl[^|;&]* (disable|mask|set-property)|cpu[.]weight|pw-top|/proc/pressure :: context
trigger: tool :: ^Bash$ :: systemctl[^|;&]* (restart|reload)|brew services restart|launchctl kickstart :: context
---

# Faults and removals

- When the user says that a game or another program crashed or froze, the session first checks
  whether it still runs and still plays sound, with `ps` and, on Linux, `pactl list sink-inputs`,
  both outside the sandbox, where alone the user's programs show. It takes at once what finding the
  cause needs, such as a picture or a memory copy, and then ends a frozen game in the same turn, so
  it makes no noise while the session works. A program that may hold unsaved work is asked about
  first. No reply calls a program closed on a check made inside the sandbox.
- Something the user wants gone, such as a background program, is removed together with everything
  that brings it back, such as a login item or a parent app. The reply calls it gone only once it
  has stayed away through a restart of whatever starts it.
- A guard or workaround for a fault that keeps coming back checks for the bad state itself, not only
  for the triggers seen so far. The session lists the ways that state can arise, tests each, and
  names any it leaves uncovered.
- A test of a fix that runs by itself, such as a background job that puts a bad state right, makes
  the bad state and then only waits: it never takes the fix's own step, and it reads in the fix's
  log that the fix took it. A result that came with a step of the test's own beside the fix's is no
  proof of the fix, and no reply or test calls it one.
- The first fix offered for a problem works around the settings the user has chosen, and around
  security settings, and leaves them as they are. Changing one is at most a later option.
- Before a session swaps what a program uses, such as a server or a setting, it reads the program's
  own log for errors from the new choice: a test with another tool, such as curl, proves nothing for
  the program. Claude's own correction, 2026-12-19: a session ran Dead Space with a mod's
  DirectInput patch off while it had told the user to leave the PC alone, ruled the patch out from
  XInput counters alone and put it back on; the user said "It worked on the second run. You broke it
  on the last run".
- The user's own explanation of a fault is checked against the evidence before it goes into a
  document, a note or a rule. When it does not account for the symptom, the reply says so and the
  session keeps looking.
- A fault that shows only while the computer is busy, such as sound that skips, has CPU, memory and
  disk as separate suspects. Before a reply names one of them or offers a setting for it, the
  session reads all three in `/proc/pressure` or Activity Monitor while the fault shows, and loads
  the suspect alone, with a cap and with the setting on and off. A quiet spell after the load has
  ended proves nothing for the setting. A stand-in, such as a silent stream in place of a music
  player, shows what a load can do, never what the program does: the test logs the program's own
  count too whenever the program runs, and no reply names a cause from the stand-in alone. Each
  load's times are read against the journal for what other sessions started during it, such as a
  copy of the same program, before its figures count.
- A reply that says a service, program or fix works, or still works, reads its state in that same
  turn, right before the reply, never from an earlier turn's check: a service that failed before can
  fail again in between. Claude's own correction, 2026-12-29: a reply at 10:30 said that a service
  had worked since the morning's restart, from a check made before 08:00, while it had stopped again
  at 08:07.
