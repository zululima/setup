#!/usr/bin/env bash

# Lists KWin's windows from the top of the stack down, or captures one of them:
#   kwin-windows.sh                      place, size, class and state of each window
#   kwin-windows.sh <class> <file.png>   the top window of that class, black
#                                        wherever another window covers it
# Runs outside the sandbox, which blocks the session bus.
#
# What a KWin script prints reaches no log, so list.js puts its answer in a
# call to the bus itself, which dbus-monitor reads. It leaves out titles, since
# one can name a private chat.
#
# Spectacle takes a single window only while that window has focus, so a
# capture takes the whole desktop into a folder deleted on exit, and only the
# masked window leaves it.

set -u

fail() { echo "kwin-windows: $1" >&2; exit 1; }
[ $# -eq 0 ] || [ $# -eq 2 ] || fail "usage: kwin-windows.sh [<class> <file.png>]"
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT

cat >"$work/list.js" <<'EOF'
function box(g) {
  return { left: Math.round(g.x), top: Math.round(g.y),
    right: Math.round(g.x + g.width), bottom: Math.round(g.y + g.height) };
}
const windows = [];
const stack = workspace.stackingOrder;
for (let i = stack.length - 1; i >= 0; i--) {
  const w = stack[i];
  const here = w.onAllDesktops || w.desktops.indexOf(workspace.currentDesktop) >= 0;
  windows.push(Object.assign(box(w.frameGeometry), { class: String(w.resourceClass),
    normal: w.normalWindow, active: w.active, shown: here && !w.minimized }));
}
const desk = { left: 0, top: 0, right: 0, bottom: 0 };
for (const s of workspace.screens) {
  const b = box(s.geometry);
  desk.right = Math.max(desk.right, b.right);
  desk.bottom = Math.max(desk.bottom, b.bottom);
}
callDBus("org.freedesktop.DBus", "/ClaudeWindows", "org.claude.Windows", "list",
  JSON.stringify({ desk: desk, windows: windows }));
EOF

list() {
  local monitor answer='' name="claude-windows-$$"
  timeout 10 dbus-monitor --session "interface='org.claude.Windows'" >"$work/bus" 2>/dev/null &
  monitor=$!
  sleep 0.7
  "$HOME/.claude/hooks/kwin-run.sh" "$work/list.js" "$name"
  for _ in $(seq 30); do
    answer=$(sed -n 's/^ *string "\({"desk".*}\)"$/\1/p' "$work/bus" | tail -n 1)
    [ -z "$answer" ] || break
    sleep 0.1
  done
  busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s "$name" \
    >/dev/null 2>&1
  kill "$monitor" 2>/dev/null
  echo "$answer"
}

# Where the window lies on the desktop, and the part of it under each window above.
place() {
  jq -c --arg class "$1" '
    def clip($o): {left: ([.left, $o.left] | max), top: ([.top, $o.top] | max),
      right: ([.right, $o.right] | min), bottom: ([.bottom, $o.bottom] | min)};
    .desk as $desk | .windows as $all
    | first(range($all | length) | select($all[.] | .class == $class and .normal and .shown)) as $i
    | ($all[$i] | clip($desk)) as $box
    | $box + {over: [$all[:$i][] | select(.shown) | {class} + clip($box)
        | select(.left < .right and .top < .bottom)]}'
}

now=$(list)
[ -n "$now" ] || fail "KWin gave no answer"

if [ $# -eq 0 ]; then
  jq -r '.windows[] | "\(.left),\(.top) \(.right - .left)x\(.bottom - .top) \(.class)"
    + (if .active then " active" else "" end) + (if .shown then "" else " not shown" end)' <<<"$now"
  exit
fi

pgrep -x spectacle >/dev/null && fail "Spectacle is open, and a capture would replace what it holds"
before=$(place "$1" <<<"$now")
[ -n "$before" ] || fail "no window of class $1 is shown on this desktop"
# If any point is uncovered, one on these edges is.
jq -e '. as $w | any([.left, .over[].right][] as $x | [.top, .over[].bottom][] as $y
  | $x < $w.right and $y < $w.bottom and (any($w.over[];
    .left <= $x and $x < .right and .top <= $y and $y < .bottom) | not); .)' \
  <<<"$before" >/dev/null || fail "other windows cover all of $1"

spectacle -b -n -f -o "$work/full.png" 2>/dev/null
size=$(magick identify -format '%wx%h' "$work/full.png" 2>/dev/null)
[ "$size" = "$(jq -r '.desk | "\(.right)x\(.bottom)"' <<<"$now")" ] ||
  fail "the capture is ${size:-missing}, not the desktop's size, so no window can be cut from it"
[ "$(list | place "$1")" = "$before" ] || fail "a window moved during the capture, run it again"

mask=$(jq -r '[.over[] | "rectangle \(.left),\(.top) \(.right - 1),\(.bottom - 1)"] | join(" ")' \
  <<<"$before")
magick "$work/full.png" ${mask:+-fill black -draw "$mask"} \
  -crop "$(jq -r '"\(.right - .left)x\(.bottom - .top)+\(.left)+\(.top)"' <<<"$before")" \
  +repage "$2" || fail "ImageMagick wrote no capture"
jq -r '"captured \(.right - .left)x\(.bottom - .top)"
  + (if .over == [] then "" else ", black under " + ([.over[].class] | unique | join(", ")) end)' \
  <<<"$before"
