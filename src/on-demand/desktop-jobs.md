---
trigger: tool :: ^(Write|Edit|Bash)$ :: claude-prompts/pending/.*(install|brew tap|npm i -g|\.github/workflows) :: block
trigger: prompt :: claude-prompts/started/
trigger: tool :: ^(Read|Bash)$ :: claude-prompts/.*-report\.md :: context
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
- A prompt file asks for a line `State: running`, `State: finished` or `State: stopped, <why>` near
  the top of its report, and the wait that the session on the M5 Air starts for it ends on the last
  two in `started/` as in `done/`, since a job with a part left open never reaches `done/`. The
  wait also ends, and says why, once the desktop has not answered on the network for 5 minutes, or
  once the job is 15 minutes past the end time the reply gave. The session then looks for what
  holds the job up and tells the user in that turn.
- What a reply says of such a job is read in that turn from the folder its file lies in, `done/`
  meaning finished, and from the first lines of its report. It never comes from an earlier reply or
  from the end of the report, where the open steps an earlier session listed can still stand: "no
  need to put the readest on desktop although it never asked that. fix" [2026-12-30], said after a
  reply on the M5 Air had an install on the desktop still waiting for a sudo password, a day after
  it had finished there. The desktop had asked about it in one question together with a fix for
  another program. Claude's reading: a new program that a prompt file installs gets a next-step box
  question of its own before the sudo prompt, which names the program and what it is for, never one
  shared with another job.
