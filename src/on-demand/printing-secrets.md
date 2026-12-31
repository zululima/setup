---
trigger: tool :: ^Bash$ :: (^|[^[:alnum:]_-])(cat|sed|head|tail|awk|less|bat)[[:space:]][^|;&]*(library/preferences/|/\.config/|/\.var/app/)[^|;&]*\.(toml|conf|ini|json|ya?ml|cfg) :: block
trigger: tool :: ^Bash$ :: redacted :: context
---

# Printing an app's settings file

- A session that reads an app's settings file prints only the keys the step needs, picked by name,
  such as `grep -nE '^(image_quality|custom-fps)' <file>`, never the whole file with its secrets
  masked. The transcript keeps what a command printed, and it syncs to the user's other machine.
- A mask that works line by line misses a value that runs over several lines, such as a saved
  password written as a list of byte numbers. When the names of the keys are not known, the session
  first lists the names alone, such as `grep -oE '^[^=]+=' <file>`.
- When a secret was printed anyway, the reply says so, names the file and how the value is
  protected there, and never repeats the value.
