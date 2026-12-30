---
trigger: tool :: ^(Write|Edit|Bash)$ :: claude-prompts/pending/.*(install|brew tap|npm i -g|\.github/workflows) :: block
trigger: prompt :: claude-prompts/started/
---

# Jobs for the CachyOS desktop that nobody sits at

- A prompt file for the desktop puts each step that an ask rule in `~/.claude/settings.json` matches,
  such as `cargo install` or `pipx install`, after every step that needs no one, in the part that
  waits for the user: "Yes, add the rule" [2026-12-30], the answer to "Shall I add a rule that jobs
  for the desktop leave installs for when you are there?", asked after a session the spawner had
  started stopped at the permission question for `cargo install`, with nobody there to answer it.
  Claude's reading: this covers every command those rules ask about, since each one stops such a
  session the same way.
- A session the spawner started that meets such a step anyway does not call it. It does each later
  step that does not need it, names the step in the report as waiting for the user and leaves the
  file in `started/`. It takes no other route to the same install, such as a built program copied
  into place.
