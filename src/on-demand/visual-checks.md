---
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: withAnimation|\.animation\(|\.transition\(|matchedGeometry|\.sheet\(|fullScreenCover|NSStatusItem|MenuBarExtra|AnimatedVisibility|AnimatedContent|ModalBottomSheet|framer-motion|AnimatePresence|@keyframes|QSystemTrayIcon|NumberAnimation|\.svg" :: context
trigger: tool :: ^Bash$ :: (^|[^[:alnum:]_.-])(magick|montage|rsvg-convert|qlmanage)[[:space:]] :: context
trigger: prompt :: flash(es|ing)([^[:alpha:]]|$)|a flash of|flicker|välky|väläh|animation|animaatio|menu ?bar|tray icon|valikkorivi|bottom sheet|sticker|(^|[^[:alpha:]])(tarra[a-zäö]*|maps?|kartta[a-zäö]*|kartan|logos?|icons?|ikoni[a-zäö]*|banner|poster|juliste[a-zäö]*|thumbnail)([^[:alpha:]]|$)|(text|font|teksti|fontti)[^.?!]{0,20}(small|tiny|pien)|(white|dark|black) (screen|mode|at start)|too (dark|bright)
---

# Checking what people see

- After building or changing something on screen that moves, hides or changes state, such as a sheet
  or a menu bar item, the session records it and steps through each transition frame by frame. It is
  done only when no flash, flicker or unintended view shows in between.
- A colour that stands in for the user's theme or background, such as a filter that covers a white
  start, is read from the theme they have saved, such as in the app's own storage, never from the
  app's stock dark theme. It takes every colour that theme's stylesheet sets, copied by a script,
  never a selection, since a colour left out keeps the light theme's dark text on the dark stand-in.
  The recording compares the colours of each step, text included, with the finished view, so a check
  that only counts white frames does not call it done. A second run blocks the theme's stylesheet,
  as when it fails to load, and compares a picture of that page with the finished view.
- A step that has the user look at something that passes in under a second, such as an app's start,
  gives the action that replays it, tested here first with the fault still in place, and what they
  see when it is right and when it is not. That action is the one the user saw the fault in, such as
  starting the browser with its tabs reopened, never a shorter one, such as a reload. Where the
  session can check the fix itself, such as by reading the saved setting, it does that and asks for
  no look at all.
- A fix kept in one computer's browser or app, such as a theme or a uBlock Origin filter, is made on
  each other computer where the user opens that site or app in the same turn: the reply gives the
  steps there too, or leaves a prompt for Claude Code there, and names each computer still without
  it. Whether the account syncs the setting or each device keeps its own is read from the app's
  source or docs, never assumed.
- Before an image, sticker, map or app screen is called done, the session views it at the size
  people will see it, such as a sticker in a chat or a map on a phone. Text and details that cannot
  be read there are made larger or taken out.
