---
trigger: prompt :: (ctrl|cmd)[ +-]?enter
trigger: prompt :: (^|[[:space:]])x[[:space:].!]*$|^x[[:space:]]
trigger: tool :: ^Skill$ :: plugin-authoring :: context
trigger: tool :: ^(Edit|Write)$ :: [.]claude/(mods|dev-mods)/ :: context
---

# A yes from another device, and mods there

- Under a reply to a prompt from another device, where the Remote Control gate that
  `~/.claude/on-demand/missing-box.md` describes keeps the box away, the grey suggestion in the
  empty prompt field is the quick yes: Tab takes it, Enter sends it. Seen on 2026-12-31 on the
  session's claude.ai page in Chrome on the M5 Air, where the text was a yes to the question both
  times. The Mac's Claude app and the iPhone are not checked.
- The `reply-button` mod draws a Yes button, pressed with a click or a bare 1, for that same case,
  and it does not show on that page. Claude Code 2.1.358 lists `ui_surface_v1` among the
  `capabilities` of a local run's `system/init` message and leaves it out of the one it sends over
  Remote Control, and the page asks for what a mod draws only when it is listed. The mod gets the
  prompt with the origin `bridge`, and `$.session.surfaces()` is empty there. Nothing a mod or a
  session sets was found to change that.
- Before a session offers or builds a mod whose row, band or pane is meant for another device, it
  opens a Remote Control session's claude.ai page in Claude in Chrome and reads whether the
  newest `system/init` in that session's events lists `ui_surface_v1`. Without it the reply says
  that the mod cannot show there. A mod is called built for a device only once its row was seen on
  that device, and a test in a terminal says nothing about any other. The session runs that test
  itself wherever Claude in Chrome reaches the device's browser, before it asks the user to try.
