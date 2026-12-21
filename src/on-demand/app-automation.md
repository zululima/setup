---
trigger: tool :: ^Bash$ :: AXUIElement|AXShowMenu|kAXFrontmost|System Events|cliclick :: context
trigger: tool :: ^(Write|Edit)$ :: AXUIElement|AXShowMenu|kAXFrontmost :: context
---

# Driving an app through accessibility

- A script that drives an app through the accessibility API or System Events, such as one that
  opens a context menu with AXShowMenu or brings an app forward with kAXFrontmost, leaves nothing it
  opened on screen. After each step that can open a menu, sheet or dialog, it lists the app's
  windows with `CGWindowListCopyWindowInfo`, where an open menu is a window above layer 0, and
  closes what it opened with AXCancel before it exits or reports, whatever its own search of the
  app's accessibility tree found: a menu that AXShowMenu opens can be missing from that tree, and a
  click or key press of the user's then picks an item in it.
- Such a script hands the front back to the app that `NSWorkspace.frontmostApplication` named when
  it started, and runs each step that brings an app forward and the steps that follow it in one
  call, since the user may be typing in another window meanwhile.
- A reply names the items a screen shows, such as the rows behind a sidebar's "Show 14 more"
  button, only from a reading of those items: the accessibility tree or a screenshot taken once the
  list is expanded. A count that matches the items expected is no such reading, since rows the app
  leaves out, such as old ones, and rows nobody expected, such as ones the app found on its own,
  can cancel out.
