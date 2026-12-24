---
trigger: prompt :: usb ?(stick|drive)|(^|[^[:alpha:]])(tikku|tikul[a-z]+|stick|windows|raspberry|nas|vps|steam ?os|steam deck|tv box)([^[:alpha:]]|$)|(friend|brother|sister|mom|mother|dad|father|colleague|coworker)s?.{0,3} (pc|computer|laptop|mac|machine)|(kaverin|veljen|siskon|äidin|isän) (kone|tietokone|läppäri)
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: claude-prompts/ :: context
---

# Commands for a machine the session cannot see

- A command for a machine the session cannot see never rests on a guessed user name, path, file name
  or way of installing. It finds these out itself, or the session asks for them first.
