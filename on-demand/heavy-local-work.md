---
trigger: tool :: ^Bash$ :: (while|until)[[:space:]].*AppleClamshellState :: block
trigger: tool :: ^Bash$ :: AppleClamshellState|local-dream\.sh[[:space:]]+start|local-review\.sh[[:space:]]+start|fine-tune-queue[[:space:]]+(add|estimate)|ollama[[:space:]]+pull|mlx_lm|(hf|huggingface-cli)[[:space:]]+download :: context
trigger: prompt :: heavy (work|run|job|stuff|thing)|local heavy|how heavy
---

# Heavy local work

The user, 2026-12-08: "we should probably not make lid close be a condition for local heavy work.
i like that when lid closed the non necessary apps get closed temporarily but waiting for lid close
for local heavy work should be removed. instead local heavy work should tell how heavy and how long
on estimate it will take"

- Heavy local work, such as training, local dreaming, a local review, a long transcription or
  conversion run or a large model download, runs lid open or shut. No script, step or background
  task waits for the lid to shut before it starts, and none stops the work when the lid opens.
  `~/bin/away-apps`, where installed, still quits the apps not needed whenever the lid shuts while
  such work holds it, and reopens them as the lid opens.
- The reply that starts or queues such work, and a question that asks for the go on it, says how
  heavy and how long it is: its peak memory in GB of the Mac's total beside the memory free now, or
  for a download its size, and its time, each with what it comes from. `fine-tune-queue add` and
  `estimate`, `local-dream.sh start` and `status`, and `local-review.sh status` print these. For
  other work the session takes them from an earlier run of the same script in its log, or else
  times a small part first and scales it, and calls a figure no run measured not measured.
