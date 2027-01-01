# Safeguard flags

Part of the `models` skill, whose `SKILL.md` says before which step to read this file.

## Safeguard flags

- The real-time cyber safeguards of Opus 5.6, Opus 5.5 and Fable 5.2 stop a session at the flagged
  message when its context reads like getting into a system, also in work that is not security
  work, such as reading a device's disk image to see how it installs and updates. Opus 5.6 carries
  the same cyber classifiers as Opus 5.5, as its launch page says. Such work moves to Sonnet 5.5,
  the one move to a cheaper model this skill makes, since a flag stops the work on any budget.
- Before a step that reads how a device or program guards itself, such as its certificates, keys,
  remote access settings, licence or bypass checks, or how it makes serial numbers or keys, a
  session on Opus 5.6, Opus 5.5 or Fable 5.2 stops and suggests moving to Sonnet 5.5: the next-step
  box asks whether it switches, with the yes first and a second button that goes on here on the
  current model. On the yes the session calls the usage mod's `switch_model` tool,
  `mcp__usage__switch_model`, with the model `claude-sonnet-5-5`, the effort `xhigh` and no session,
  which switches it once that turn ends, and ends the turn there with a next-step box that asks
  whether to go on with the step on Sonnet 5.5, Go on first. The `PreToolUse` hook
  `~/.claude/hooks/safeguard-step-ask.sh` puts such a Bash, Read or Grep call to the user first,
  with that suggestion, when it reads a private key or certificate, the keychain's secrets, a
  licence, serial or DRM check, or a firmware or disk image. A deny is the yes to the move, and an
  allow runs the call here and asks no more about that kind in the session.
- Every move to Sonnet 5.5 around a flag lands at xhigh, its strongest effort short of max: 61.5 on
  Terminal-Bench 4.0 against 28.8 at medium, which is its default in the model catalog, and 52.1
  on FrontierCode 1.1 against 36.5, so the work and the session's next choices, such as which model
  the task goes to after it, keep the judgement they had on Opus 5.5 at xhigh. The app's
  `set_session_model` changes the model alone and the session keeps its effort, so every move
  through it, the usage mod's switch included, names xhigh too. A transcript gives each response's
  effort but no line for an effort the app sets, so an effort that changes after a `/model` line
  there may come from such a call rather than from a saved level. `modelSettings` in
  `~/.claude/settings.json` saves xhigh for `claude-sonnet-5-5` for a change of model that takes
  the new model's saved level. Whether a pick in the model menu takes that level or keeps the
  session's effort is not checked: both are xhigh for a session that ran at xhigh on Opus 5.5.
- Claude Code also moves a flagged session to another model by itself, such as Opus 4.8 after a
  `cyber` flag on Opus 5.5, and keeps the session's effort: its transcript then holds a system
  entry whose `subtype` is `model_refusal_fallback`, with `originalModel` and `fallbackModel`.
  After such a move the desktop app refuses the session's own `set_session_model`, which the usage mod's
  switch goes through, and asks for the model menu instead, while `set_session_effort` still goes
  through. So such a session never calls `switch_model` with a model, which would leave it on the
  fallback model with the new effort alone: a move to Sonnet 5.5 there is the user's pick in the
  model menu, and the reply asks for that pick rather than reporting a switch.
- The `UserPromptSubmit` hook `~/.claude/hooks/safeguard-flag-suggest.sh` holds the first typed
  prompt of a session on Opus 5.6, Opus 5.5 or Fable 5.2 that names a vulnerability, an exploit, an
  injection, brute force or the like, before the model reads it, with a notice that suggests Sonnet
  5.5 or a rewording. Sent again it goes through, and the session is not asked again. It misses a
  flag that comes from what a session reads later, which the rule above on such steps is for. It
  keeps the prompt from the model, not from Anthropic: while Remote Control is on, the session's
  transcript is stored on Anthropic's servers, so no reply calls the hold a way to keep a message on
  the machine.
- A session that a flag stopped cannot reply. The same hook holds the first prompt sent to it after
  the block with a notice, and lets the next prompt through. The notice suggests picking Sonnet
  5.5 in the model menu for a `cyber` or `cryptanalysis` flag: the move was tried on cyber flags,
  and Anthropic's note on the cryptanalysis safeguards names no Sonnet model. For a `frontier_llm`
  flag, which Opus 5.6 raises on LLM pretraining topics such as tokenizers, architectures and
  scaling, it suggests Opus 5.5, the fallback the Claude Code docs give for that flag on Opus 5.6.
  That move is not tried here, and the platform docs list the flag for Sonnet 5.6 too. For a flag of
  any other category, or of none, the notice calls the move to Sonnet 5.5 untried and names, as the
  other route, a new session whose first prompt says what the work is for. When the user shows
  another session such a block, by a screenshot of the card or in words, that session offers in its
  next-step box to move the stopped one to Sonnet 5.5, or to Opus 5.5 after a `frontier_llm` flag,
  and on yes calls `set_session_model` on it with `claude-sonnet-5-5` or `claude-opus-5-5` and
  `set_session_effort` with `xhigh`, and sends it, with `send_message`, the task to go on from what
  it found. The stopped session's transcript holds the block as an assistant message whose
  `stop_reason` is `refusal`.
- The card's "Apply for verification" opens Anthropic's Cyber Verification Program, which is for
  security work. Its Defense Access tier takes individuals on Pro, Max and Ultra too, such as
  open-source maintainers and independent researchers, its other tiers organisations only. It asks
  for identity or business verification and data retention, and needs a second approval for work
  done for a customer. No reply recommends it for work that is not security work.
