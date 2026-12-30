#!/bin/zsh
# Run by the shot-relay program beside it, which the LaunchAgent
# local.claude.shot-relay starts whenever the iCloud Drive folder that the
# iPhone's send-to-mac and send-photos-to-mac shortcuts save into changes, and
# every 10 minutes. Moves each file from there into ~/Misc, a Syncthing folder
# that carries it to another computer, so iCloud Drive keeps none. A file
# iCloud has not downloaded yet is asked for with
# brctl download (still there on macOS 27, though its help no longer lists it)
# and moves once it is local and its size has held for $settle seconds.
# It also copies the word on or off that work-mode-on and work-mode-off save on
# the iPhone to the file the away-push mod reads, in that same synced folder.

src="$HOME/Library/Mobile Documents/iCloud~is~workflow~my~workflows/Documents/iphone-shots"
dst="$HOME/Misc/iphone-shots"
mode_src="${src:h}/state/work-mode.txt"
mode_dst="$HOME/Misc/.claude-away-push/work-mode"
settle=10
give_up=1800

note() { print "$(date '+%F %T') $*" }
dataless() { (( 0x$(stat -f %Xf "$1") & 0x40000000 )) }
mb() { printf '%.1f MB' $(( $(stat -f %z "$1") / 1048576.0 )) }

# Fails while iCloud still has to download the word.
copy_mode() {
  [[ -f $mode_src && -d ${mode_dst:h} ]] || return 0
  if dataless "$mode_src"; then
    brctl download "$mode_src" >/dev/null 2>&1
    return 1
  fi
  local word=${$(<"$mode_src")//[[:space:]]/}
  [[ $word == (on|off) ]] || return 0
  [[ -f $mode_dst && $(<"$mode_dst") == $word ]] && return 0
  print -r -- $word >"$mode_dst" && note "work mode $word"
}

[[ -d $src ]] || exit 0
mkdir -p "$dst" || { note "cannot create $dst"; exit 1; }

typeset -A asked size failed
start=$(date +%s)
while :; do
  waiting=()
  copy_mode || waiting+=(${mode_src:t})
  for f in "$src"/.*.icloud(N); do
    real="$src/${${f:t}#.}"; real=${real%.icloud}
    if [[ -z ${asked[$real]} ]]; then
      asked[$real]=1
      err=$(brctl download "$real" 2>&1) || note "${real:t}: brctl download failed: $err"
    fi
    waiting+=(${real:t})
  done
  for f in "$src"/*(N.); do
    name=${f:t}
    [[ -n ${failed[$f]} ]] && continue
    if dataless "$f"; then
      if [[ -z ${asked[$f]} ]]; then
        asked[$f]=1
        err=$(brctl download "$f" 2>&1) || note "$name: brctl download failed: $err"
      fi
      waiting+=($name); continue
    fi
    now=$(stat -f %z "$f")
    if [[ ${size[$f]} != $now ]]; then
      size[$f]=$now; waiting+=($name); continue
    fi
    target="$dst/$name"
    if [[ -e $target ]]; then
      if cmp -s "$f" "$target"; then
        rm -f "$f" && note "$name: already in $dst, removed from iCloud"
        continue
      fi
      n=2
      while [[ -e "$dst/${name:r}-$n.${name:e}" ]]; do (( n++ )); done
      target="$dst/${name:r}-$n.${name:e}"
    fi
    s=$(mb "$f")
    if err=$(mv -n "$f" "$target" 2>&1) && [[ ! -e $f ]]; then
      note "$name: moved to ${target:t} ($s)"
    else
      failed[$f]=1
      note "$name: not moved, left in iCloud: ${err:-mv left the file in place}"
    fi
  done
  (( ${#waiting} )) || break
  if (( $(date +%s) - start > give_up )); then
    note "not local after $(( give_up / 60 )) min, left in iCloud until the next run: ${(j:, :)waiting}"
    break
  fi
  sleep $settle
done
