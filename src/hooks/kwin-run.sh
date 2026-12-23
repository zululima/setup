#!/bin/sh

# Loads a KWin script under a name and runs it: kwin-run.sh <file> <name>.
# A file that ends in .qml is loaded as a QML script, any other as JavaScript.
# The caller unloads it by that name once it has done its work. Exits 1 when
# KWin did not answer or the script could not be run.
#
# KWin numbers a new script by how many scripts are loaded and registers it on
# D-Bus as /Scripting/Script<n>. When a script loaded earlier still holds that
# path, the new one gets none, and a run call on the path reaches the older
# script, so the new one never runs. An empty script loaded in its place takes
# up the number, and the next load gets a free one.

kwin() { busctl --user call org.kde.KWin "$@" 2>/dev/null; }
taken=$(busctl --user tree --list org.kde.KWin 2>/dev/null | sed -n 's|^/Scripting/Script||p')
kwin /Scripting org.kde.kwin.Scripting unloadScript s "$2" >/dev/null
case $1 in *.qml) load=loadDeclarativeScript ;; *) load=loadScript ;; esac
pads=
status=1
for i in 1 2 3 4 5 6 7 8; do
  id=$(kwin /Scripting org.kde.kwin.Scripting $load ss "$1" "$2" | awk '{print $2}')
  case $id in '' | -*) break ;; esac
  if ! printf '%s\n' $taken | grep -qx "$id"; then
    kwin "/Scripting/Script$id" org.kde.kwin.Script run >/dev/null && status=0
    break
  fi
  kwin /Scripting org.kde.kwin.Scripting unloadScript s "$2" >/dev/null
  kwin /Scripting org.kde.kwin.Scripting unloadScript s "$2-pad$i" >/dev/null
  kwin /Scripting org.kde.kwin.Scripting loadScript ss /dev/null "$2-pad$i" >/dev/null
  pads="$pads $2-pad$i"
done
for pad in $pads; do
  kwin /Scripting org.kde.kwin.Scripting unloadScript s "$pad" >/dev/null
done
exit $status
