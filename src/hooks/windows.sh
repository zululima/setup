#!/usr/bin/env bash

# Lists the windows on screen, so a session can look for what its work left
# there with no picture of what the user has open. On macOS each line is a
# program and the window id that screencapture -l takes, on Linux it is what
# kwin-windows.sh prints. It leaves out titles, since one can name a private
# chat, and on macOS the Dock, the menu bar and its icons, layers 20 to 25,
# but not an open menu, layer 101. Behind the lock screen or with the lid shut
# macOS counts hardly any window as on screen, so there it lists every window
# but those of macOS's own helpers, and says so. Runs outside the sandbox,
# since macOS gives no list inside it.

set -u

[ "$(uname)" = Darwin ] || exec "$HOME/.claude/skills/cachyos/kwin-windows.sh"

osascript -l JavaScript -e 'ObjC.import("CoreGraphics");
  const read = ref => ObjC.deepUnwrap(ObjC.castRefToObject(ref));
  const locked = read($.CGSessionCopyCurrentDictionary()).CGSSessionScreenIsLocked;
  const helper = /^(loginwindow|CursorUIViewService|AutoFill|Siri)$/;
  const shows = w => !helper.test(w.kCGWindowOwnerName) && w.kCGWindowAlpha > 0 &&
    w.kCGWindowBounds.Width > 60 && w.kCGWindowBounds.Height > 60;
  const list = option => read($.CGWindowListCopyWindowInfo(option, 0))
    .filter(w => (w.kCGWindowLayer >= 0 && w.kCGWindowLayer < 20) || w.kCGWindowLayer === 101);
  const seen = locked ? [] : list(1 | 16);
  const lines = (seen.length ? seen : list(16).filter(shows)).map(w => w.kCGWindowOwnerName + " " + w.kCGWindowNumber);
  if (!seen.length) lines.unshift((locked ? "The screen is locked" : "No window is on screen, as with the lid shut") +
    ", so hidden and minimised windows are listed too:");
  lines.join("\n")' 2>/dev/null || {
  echo "windows: macOS gave no list, as in the sandbox, so run this outside it" >&2
  exit 1
}
