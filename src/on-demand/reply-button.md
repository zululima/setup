---
trigger: prompt :: (ctrl|cmd)[ +-]?enter
trigger: prompt :: (^|[[:space:]])x[[:space:].!]*$|^x[[:space:]]
---

# The Yes button for prompts from another device

- The `reply-button` mod draws a Yes button of its own above the prompt field where the Remote
  Control gate that `~/.claude/on-demand/missing-box.md` describes keeps the box away: under a reply
  to a prompt from another device, and under each reply after it until the user types a prompt in
  the host's own app. A click or a bare 1 in the empty field sends Yes. It shows only when the
  reply's last line is a question that yes answers, so none under one that opens on a word such as
  which or offers two choices, and only in a session whose process started after the mod was added
  to `CLAUDE_CODE_PLUGIN_DIRS`. A mod cannot take Ctrl+Enter or Cmd+Enter. Its types say that a
  press backs an approval only at the user's own machine, so a step that auto mode refuses after a
  press on another device needs the user's yes typed.
