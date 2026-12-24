---
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: withAnimation|\.animation\(|\.transition\(|matchedGeometry|\.sheet\(|fullScreenCover|NSStatusItem|MenuBarExtra|AnimatedVisibility|AnimatedContent|ModalBottomSheet|framer-motion|AnimatePresence|@keyframes|QSystemTrayIcon|NumberAnimation|\.svg" :: context
trigger: tool :: ^Bash$ :: (^|[^[:alnum:]_.-])(magick|montage|rsvg-convert|qlmanage)[[:space:]] :: context
trigger: prompt :: flash(es|ing)([^[:alpha:]]|$)|a flash of|flicker|välky|väläh|animation|animaatio|menu ?bar|tray icon|valikkorivi|bottom sheet|sticker|(^|[^[:alpha:]])(tarra[a-zäö]*|maps?|kartta[a-zäö]*|kartan|logos?|icons?|ikoni[a-zäö]*|banner|poster|juliste[a-zäö]*|thumbnail)([^[:alpha:]]|$)|(text|font|teksti|fontti)[^.?!]{0,20}(small|tiny|pien)
---

# Checking what people see

- After building or changing something on screen that moves, hides or changes state, such as a sheet
  or a menu bar item, the session records it and steps through each transition frame by frame. It is
  done only when no flash, flicker or unintended view shows in between.
- Before an image, sticker, map or app screen is called done, the session views it at the size
  people will see it, such as a sticker in a chat or a map on a phone. Text and details that cannot
  be read there are made larger or taken out.
