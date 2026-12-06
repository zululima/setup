#!/usr/bin/env bash
# Claude Code keys each project folder under ~/.claude/projects by the absolute
# path it ran in, so the same project is -Users-me-Projects-x on the Mac and
# -home-me-Projects-x on Linux. On a machine whose home differs from the one in
# canonical-home, this script merges each real folder keyed by this machine's
# home into the canonical one and leaves a relative symlink in its place, and
# links every canonical folder, so both machines read and write the same
# transcripts and memory. On the canonical machine it does nothing.
#
# Syncthing ignores /projects/-home-*, so the links stay on this machine. A file
# on both sides is kept: a .jsonl transcript that is not a copy of the other
# gets the other's lines appended, and any other file is kept beside the
# canonical one as <name>.from-<host>-<time>.<ext> and named in the log.
set -u
root="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
projects="$root/projects"
canonical="$(head -n 1 "$root/machine-sync/canonical-home" 2>/dev/null)"
[ -n "$canonical" ] && [ "$canonical" != "$HOME" ] && [ -d "$projects" ] || exit 0
state="${XDG_STATE_HOME:-$HOME/.local/state}/claude-project-keys"
mkdir -p "$state" || exit 1
log="$state/log"
key() { printf '%s' "$1" | sed 's/[^A-Za-z0-9]/-/g'; }
mine="$(key "$HOME")"
theirs="$(key "$canonical")"
host="$(uname -n | cut -d. -f1)"
stamp="$(date +%Y%m%d-%H%M%S)"
note() { printf '%s %s\n' "$(date '+%F %T')" "$*" >> "$log"; }

# Moves the contents of folder $1 into folder $2; removes $1 unless $3 is keep.
merge() {
  local src="$1" dst="$2" entry name base ext s d
  mkdir -p "$dst" || return 1
  for entry in "$src"/* "$src"/.[!.]* "$src"/..?*; do
    [ -e "$entry" ] || [ -L "$entry" ] || continue
    name="${entry##*/}"
    if [ ! -e "$dst/$name" ] && [ ! -L "$dst/$name" ]; then
      mv "$entry" "$dst/$name"
    elif [ -d "$entry" ] && [ ! -L "$entry" ] && [ -d "$dst/$name" ]; then
      merge "$entry" "$dst/$name"
    elif cmp -s "$entry" "$dst/$name"; then
      rm -f "$entry"
    elif [ "${name%.jsonl}" != "$name" ]; then
      s=$(wc -c < "$entry"); d=$(wc -c < "$dst/$name")
      if [ "$s" -le "$d" ] && head -c "$s" "$dst/$name" | cmp -s - "$entry"; then
        rm -f "$entry"
      elif head -c "$d" "$entry" | cmp -s - "$dst/$name"; then
        mv -f "$entry" "$dst/$name"
      else
        cat "$entry" >> "$dst/$name" && rm -f "$entry" && note "appended $entry to $dst/$name"
      fi
    else
      base="${name%.*}"; ext=".${name##*.}"
      if [ "$base" = "$name" ] || [ -z "$base" ]; then base="$name"; ext=""; fi
      mv "$entry" "$dst/$base.from-$host-$stamp$ext"
      note "kept both: $dst/$name and $dst/$base.from-$host-$stamp$ext"
    fi
  done
  [ "${3:-}" = keep ] || rmdir "$src" 2>/dev/null || note "could not empty $src"
}

for dir in "$projects/$mine" "$projects/$mine"-*; do
  [ -d "$dir" ] && [ ! -L "$dir" ] || continue
  name="${dir##*/}"
  target="$theirs${name#"$mine"}"
  # A session writing here keeps its open file; one that opens files by name
  # may leave new pieces behind, which the second merge picks up.
  merge "$dir" "$projects/$target" keep
  aside="$state/merging-$name-$$"
  mv "$dir" "$aside" || continue
  if ! ln -s -- "$target" "$dir"; then mv "$aside" "$dir"; continue; fi
  merge "$aside" "$projects/$target"
  note "merged $name into $target"
done

for dir in "$projects/$theirs" "$projects/$theirs"-*; do
  [ -e "$dir" ] || continue
  name="${dir##*/}"
  case "$name" in "$theirs"-Library-*) continue ;; esac
  link="$projects/$mine${name#"$theirs"}"
  [ -e "$link" ] || [ -L "$link" ] || ln -s -- "$name" "$link"
done

for link in "$projects/$mine" "$projects/$mine"-*; do
  [ -L "$link" ] && [ ! -e "$link" ] && rm -f "$link"
done
exit 0
