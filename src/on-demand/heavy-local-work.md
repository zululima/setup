---
trigger: tool :: ^Bash$ :: (while|until)[[:space:]].*AppleClamshellState :: block
trigger: tool :: ^Bash$ :: AppleClamshellState|local-dream\.sh[[:space:]]+start|fine-tune-queue[[:space:]]+(add|estimate)|ollama[[:space:]]+(pull|create|run|serve)|mlx_lm|(hf|huggingface-cli)[[:space:]]+download :: context
trigger: prompt :: heavy (work|run|job|stuff|thing)|local heavy|how heavy
---

# Heavy local work

The user, 2026-12-08: "we should probably not make lid close be a condition for local heavy work.
i like that when lid closed the non necessary apps get closed temporarily but waiting for lid close
for local heavy work should be removed. instead local heavy work should tell how heavy and how long
on estimate it will take"

- Heavy local work, such as training, local dreaming, a long transcription or conversion run or a
  large model download, runs lid open or shut. No script, step or background
  task waits for the lid to shut before it starts, and none stops the work when the lid opens.
  `~/bin/away-apps`, where installed, still quits the apps not needed whenever the lid shuts while
  such work holds it, and reopens them as the lid opens.
- The reply that starts or queues such work, and a question that asks for the go on it, says how
  heavy and how long it is: its peak memory in GB of the Mac's total beside the memory free now, or
  for a download its size, and its time, each with what it comes from. `fine-tune-queue add` and
  `estimate`, and `local-dream.sh start` and `status` print these. For other work the session
  takes them from an earlier run of the same script in its log, or else times a small part first
  and scales it, and calls a figure no run measured not measured.
- A local model a session sets up for the user to chat or work with opens in an app they already
  use, such as OpenCode, under a short name in its list of models, with no command to start or run
  it: "those commands are incredibly too much. cant i just use them easily inside opencode or claude
  code" [2026-12-30], said after a reply gave two long terminal commands for chatting with a new
  Ollama model. Claude's reading: the session makes and tests that setup before the reply that hands
  the model over. The same holds for any other local tool made to be used from an app.
- What such a model or tool needs running, such as Ollama, starts when the app first uses it and
  stops once it is unused, never at login: "doesnt that eat resources? can it just open when i set a
  new tab that uses local models?" [2026-12-30], said after a reply asked to start Ollama at every
  login. Claude's reading: a reply proposes something that runs all the time only when the app
  offers no way to start it on use, and then gives its measured memory and processor time.
