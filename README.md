My setup and how I work with it, made public so you can borrow from it. Most of it stops a mistake
Claude Code makes again and again before it happens, and every commit quotes the prompts behind it
in [`PROMPTS.md`](src/PROMPTS.md).

```mermaid
flowchart TD
  rules["CLAUDE.md<br>the rules"] -->|every session| cc(["Claude Code"])
  hooks["hooks/<br>stop mistakes"] -->|every prompt and tool call| cc
  skills["skills/<br>steps for a task"] -->|when a task needs one| cc
  mods["mods/<br>usage gauge"] -->|in the desktop app| cc
  dream["workflows/<br>weekly review"] -->|when I type /dream| cc
```

**Docs:** [how it works](src/docs/how-it-works.md), [what you get](src/docs/what-you-get.md), [how I
work](src/docs/how-i-work.md), [my Mac](src/docs/mac.md), [my Linux desktop](src/docs/linux.md), [my
iPhone](src/docs/iphone.md), [evals](src/docs/evals.md), [install](src/docs/install.md).

[CC BY-SA 4.0](LICENSE-CC-BY-SA-4.0): `CLAUDE.md`, `PROMPTS.md`, `docs/`, `SKILL.md` files, this
README. [Apache-2.0](src/mods/theme-by-charge/hooks/scenes/LICENSE): the four theme scenes copied
from Anthropic's Theme Examples. [AGPL-3.0-or-later](LICENSE): the rest.
