---
trigger: prompt :: usb ?(stick|drive)|(^|[^[:alpha:]])(tikku|tikul[a-z]+|stick|windows|raspberry|nas|vps|steam ?os|steam deck|tv box)([^[:alpha:]]|$)|(friend|brother|sister|mom|mother|dad|father|colleague|coworker)s?.{0,3} (pc|computer|laptop|mac|machine)|(kaverin|veljen|siskon|äidin|isän) (kone|tietokone|läppäri)
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: claude-prompts/ :: context
---

# Commands for a machine the session cannot see

- A command for a machine the session cannot see never rests on a guessed user name, path, file name
  or way of installing. It finds these out itself, or the session asks for them first.
- Before a session picks, builds or writes an operating system, an install image or a boot stick for
  a computer, it knows that computer's model. It asks for the model when no prompt names it, also
  when a note lists another computer of the user's. From the maker's manual it reads whether the
  processor is 32-bit or 64-bit, the memory and disk the computer can have and how it starts from a
  stick, and the image it picks fits all of them. A test in a virtual machine shows none of these.
- A step inside a machine's own setup screen, such as a BIOS setup, starts from the page that opens
  first and names every key from there to the setting, as the maker's manual gives them: the keys
  that move between pages and how many presses, the one that changes a value and the one that saves.
  It never says that a key opens a page when the key opens only the setup that holds the page.
