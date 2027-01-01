---
trigger: prompt :: fine[- ]?tun|finetun|distill|(^|[^[:alpha:]])(lora|train|training|trained|dataset|datasets)([^[:alpha:]]|$)|hienosää|koulutusdata|opetusdata
trigger: tool :: ^Bash$ :: fine-tune-queue[[:space:]]+add :: block
trigger: tool :: . :: fine-tune|mlx_lm|mlx-lora|lora-adapter :: context
---

# Sets that train a model

- No output of Claude goes into what a model is trained to write, without Anthropic's prior
  authorization, which its Usage Policy requires (https://www.anthropic.com/legal/aup): no answer,
  label or target, such as a subagent's labels, a dream run's verdicts, a transcript Claude
  corrected or a rewrite the user accepted. Those come from the user's own words and labels, a
  named person's own wording, or sources whose terms allow training.
- Claude's text may stand in what a model only reads, such as a draft or translation Claude wrote
  that a person then corrected, Claude's lines in a conversation the model judges, or an
  instruction a session wrote, when the training job masks that input out of the loss, such as
  mlx-lm's `--mask-prompt`, so the model never learns to write it. That this falls outside the
  policy is the user's reading of "Use outputs to train an AI model", not one Anthropic has
  confirmed.
- A reply that plans or checks a set names who wrote each side of a row, its input text and its
  answer, and whether the job masks the input. A reply that gives these rules as the reason for a
  step names the Usage Policy as their source, never the user's wish.
- A step that writes a set anew or changes one counts its rows before and after, and the rows
  whose text changed. A row, or a part of one, that the user did not ask to drop, shorten or
  reword stays as it was, and a doubt about its content, such as a risk the session sees in it, is
  asked about instead. The reply gives the counts.
