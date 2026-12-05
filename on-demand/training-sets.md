---
trigger: prompt :: fine[- ]?tun|finetun|distill|(^|[^[:alpha:]])(lora|train|training|trained|dataset|datasets)([^[:alpha:]]|$)|hienosää|koulutusdata|opetusdata
trigger: tool :: ^Bash$ :: fine-tune-queue[[:space:]]+add :: block
trigger: tool :: . :: fine-tune|mlx_lm|mlx-lora|lora-adapter :: context
---

# Sets that train a model

- No output of Claude, such as a subagent's labels, a dream run's verdicts, a transcript Claude
  corrected or a rewrite the user accepted, goes into a set that trains or fine-tunes a model
  without Anthropic's prior authorization, which its Usage Policy requires
  (https://www.anthropic.com/legal/aup). Such a set comes from the user's own words and labels or
  from sources whose terms allow training, and a reply that plans one names where its labels come
  from. A reply that gives this rule as the reason for a step names the Usage Policy as its source,
  never the user's wish.
