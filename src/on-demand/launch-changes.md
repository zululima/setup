---
trigger: tool :: ^(Write|Edit|MultiEdit|Bash)$ :: LaunchOptions|localconfig\.vdf|compatibilitytools\.d|LD_PRELOAD=|DYLD_INSERT_LIBRARIES|WINEDLLOVERRIDES|user\.reg|AppDefaults|/autostart/|\.desktop"|ProgramArguments|ExecStart= :: context
trigger: prompt :: launch (option|command|script)|käynnistysvalin|(game|app|program|peli|ohjelma|sovellus)[^.?!]{0,20}((did|does|is|wo|ca)n.?t|not) (start|launch|open)|ei (käynnisty|lähde käyntiin)|(start|launch|käynnist)[^.?!]{0,30}(steam|proton|wrapper|gamescope)
---

# Changes to how a program starts

- A change to how a program starts on one of the user's devices is tested first in the environment
  its real launcher gives it, such as Steam with the libraries it adds. It logs its errors and goes
  back by itself to the last start that worked, so a failed try never leaves the program unable to
  start. A setting the program reads at start, such as one in a Wine registry file, is such a
  change.
- What no test can give the start, such as an online sign-in or an anticheat, the reply names beside
  the change, with the words that the program may fail to start for that reason and how the change
  is taken back. No reply says that the program works now until the user's own start has worked.
