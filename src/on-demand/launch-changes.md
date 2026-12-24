---
trigger: tool :: ^(Write|Edit|MultiEdit|Bash)$ :: LaunchOptions|localconfig\.vdf|compatibilitytools\.d|LD_PRELOAD=|DYLD_INSERT_LIBRARIES|WINEDLLOVERRIDES|/autostart/|\.desktop"|ProgramArguments|ExecStart= :: context
trigger: prompt :: launch (option|command|script)|käynnistysvalin|(game|app|program|peli|ohjelma|sovellus)[^.?!]{0,20}((did|does|is|wo|ca)n.?t|not) (start|launch|open)|ei (käynnisty|lähde käyntiin)|(start|launch|käynnist)[^.?!]{0,30}(steam|proton|wrapper|gamescope)
---

# Changes to how a program starts

- A change to how a program starts on one of the user's devices is tested first in the environment
  its real launcher gives it, such as Steam with the libraries it adds. It logs its errors and goes
  back by itself to the last start that worked, so a failed try never leaves the program unable to
  start.
