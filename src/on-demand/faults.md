---
trigger: prompt :: (^|[^[:alpha:]])(again|stuck|broken|broke|wtf|fix|fixed|taas|rikki|jumissa|korjaa)([^[:alpha:]]|$)|(does ?n.?t|do ?n.?t|did ?n.?t|not|is ?n.?t) work|won.?t (start|open|stop|turn)|ei (toimi|aukea|käynnisty)|(comes?|came|coming|is|are) back|get rid of|uninstall|(^|[^[:alpha:]])(remove|disable|eroon)([^[:alpha:]]|$)
trigger: prompt :: caused by|the (cause|reason) (is|was)|(i think|probably|maybe) (it.?s |that.?s |its )?because|johtuu|syy on
trigger: tool :: ^Bash$ :: defaults write|kwriteconfig6|gsettings set|sysadminctl|spctl|csrutil|launchctl (bootout|disable|remove|unload)|systemctl[^|;&]* (disable|mask) :: context
---

# Faults and removals

- Something the user wants gone, such as a background program, is removed together with everything
  that brings it back, such as a login item or a parent app. The reply calls it gone only once it
  has stayed away through a restart of whatever starts it.
- A guard or workaround for a fault that keeps coming back checks for the bad state itself, not only
  for the triggers seen so far. The session lists the ways that state can arise, tests each, and
  names any it leaves uncovered.
- The first fix offered for a problem works around the settings the user has chosen, and around
  security settings, and leaves them as they are. Changing one is at most a later option.
- The user's own explanation of a fault is checked against the evidence before it goes into a
  document, a note or a rule. When it does not account for the symptom, the reply says so and the
  session keeps looking.
