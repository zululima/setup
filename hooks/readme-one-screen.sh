#!/usr/bin/env bash

# Claude Code PostToolUse hook. A project's README fits one screen on GitHub, as the pages skill
# says: at most 590 pixels from the top of its tab bar to its last line at 1440x730. Sessions that
# never load that skill write READMEs several screens long. After a Write or Edit of the README.md
# at the top of a git work tree, or a Bash command that names README.md and changed one there in the
# last two minutes, this estimates the README's height from GitHub's stylesheet and the size of its
# pictures, and over 590 says so on stderr, which exit code 2 shows to the model. The estimate came
# within 8 pixels of four READMEs measured in Chrome. It looks only at a repository with no origin
# yet or one owned by an account gh is signed in to, since a team's README keeps its team's length.

set -u
command -v jq >/dev/null 2>&1 || exit 0

tool="" cwd="" file="" cmd=""
{
  IFS= read -r tool
  IFS= read -r cwd
  IFS= read -r file
  IFS= read -r -d '' cmd
} < <(jq -r '.tool_name // "", .cwd // "", .tool_input.file_path // "", .tool_input.command // ""' \
  2>/dev/null)

case "$tool" in
  Write | Edit | MultiEdit) candidates="$file" ;;
  Bash)
    case "$cmd" in *[Rr][Ee][Aa][Dd][Mm][Ee].md*) ;; *) exit 0 ;; esac
    dirs="$(printf '%s\n' "$cwd"
      printf '%s\n' "$cmd" | grep -o -E '(^|[;&|( ])cd +[^ ;&|)]+' | sed -E 's/^.?cd +//; s/["'\'']//g')"
    # bash 3.2 ends a $(...) at a case pattern's ")" unless the pattern opens with "(".
    candidates="$(printf '%s\n' "$cmd" | grep -o -E "[^[:space:]\"'=;|&<>()]*[Rr][Ee][Aa][Dd][Mm][Ee]\.md" |
      while IFS= read -r name; do
        case "$name" in
          ("~/"*) printf '%s\n' "$HOME/${name#"~/"}" ;;
          (/*) printf '%s\n' "$name" ;;
          (*) printf '%s\n' "$dirs" | while IFS= read -r d; do
               case "$d" in ("~/"*) d="$HOME/${d#"~/"}" ;; ("~") d="$HOME" ;; esac
               case "$d" in (/*) ;; (*) d="$cwd/$d" ;; esac
               printf '%s\n' "$d/$name"
             done ;;
        esac
      done | while IFS= read -r f; do [ -n "$(find "$f" -mmin -2 2>/dev/null)" ] && printf '%s\n' "$f"; done)"
    ;;
  *) exit 0 ;;
esac

hosts="${GH_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/gh}/hosts.yml"
logins="$(awk '/^[^ ]/ { gh = ($0 == "github.com:") } gh && /^    [^ ]/ { users = ($0 ~ /^    users:/) }
  gh && users && /^        [^ ]+:/ { sub(/^ +/, ""); sub(/:.*/, ""); print }
  gh && /^    user: / { print $2 }' "$hosts" 2>/dev/null)"

# Each picture's own width and height, read from a PNG's header or an SVG's viewBox.
picture_sizes() {
  local dir="$2" src w h
  grep -o -E '<img[^>]*src="[^"]+"|!\[[^]]*\]\([^) ]+' "$1" | sed -E 's/.*src="//; s/"$//; s/.*\]\(//' |
    while IFS= read -r src; do
      w="" h=""
      case "$src" in
        *.png | *.PNG)
          set -- $(od -An -tu1 -j16 -N8 "$dir/$src" 2>/dev/null)
          [ $# -eq 8 ] && w=$(($1 * 16777216 + $2 * 65536 + $3 * 256 + $4)) &&
            h=$(($5 * 16777216 + $6 * 65536 + $7 * 256 + $8)) ;;
        *.svg | *.SVG)
          set -- $(head -c 2000 "$dir/$src" 2>/dev/null | tr '\n' ' ' |
            sed -n -E 's/.*viewBox="[-0-9. ]* [-0-9.]+ ([0-9.]+) ([0-9.]+)".*/\1 \2/p')
          [ $# -eq 2 ] && w=$1 && h=$2 ;;
      esac
      [ -n "$w" ] && [ "$w" != 0 ] && printf '%s %s %s\n' "$src" "$w" "$h"
    done
}

# Pixels from the top of the tab bar to the last line: 16 pixel text on 24 pixel lines about 115
# characters wide, 16 pixels under each block, headings and tables as GitHub draws them, a picture
# scaled to the README's width of 860, and 270 for one whose size cannot be read.
estimate() {
  { echo "-"; picture_sizes "$1" "$2"; } | awk '
    function shown(s) {
      gsub(/!\[[^\]]*\]\([^)]*\)/, "", s); gsub(/\]\([^)]*\)/, "", s); gsub(/<[^>]*>/, "", s)
      gsub(/[*`]/, "", s); gsub(/\[/, "", s); gsub(/\]/, "", s); gsub(/^[ \t]+|[ \t]+$/, "", s)
      return length(s) + 1
    }
    function add(h, top) { y += (y ? top : 0) + h; gap = 16 }
    function flush() { if (text) add(24 * int((text + width - 1) / width), top); text = 0 }
    function picture(line,  src, w) {
      src = line; sub(/.*src="/, "", src); sub(/".*/, "", src)
      if (src == line) { sub(/.*\]\(/, "", src); sub(/[) ].*/, "", src) }
      if (!(src in pw)) return 270
      w = pw[src] < 860 ? pw[src] : 860
      if (match(line, /width="[0-9]+%"/)) w = 860 * substr(line, RSTART + 7, RLENGTH - 9) / 100
      else if (match(line, /width="[0-9]+"/)) w = substr(line, RSTART + 7, RLENGTH - 8) + 0
      return ph[src] * w / pw[src]
    }
    FNR == NR { if ($1 != "-") { pw[$1] = $2; ph[$1] = $3 } next }
    fence {
      if ($0 ~ /^ *(```|~~~)/) { fence = 0; add(kind ~ /mermaid/ ? 260 : 32 + 20 * code, gap) }
      else code++
      next
    }
    details { if ($0 ~ /<\/details>/) details = 0; next }
    /^ *(```|~~~)/ { flush(); item = 0; fence = 1; code = 0; kind = $0; next }
    /<details/ { flush(); item = 0; add(24, gap); details = ($0 !~ /<\/details>/); next }
    /^[ \t]*$/ || /^ *<\/?(p|div|picture|source)[ >]/ || /^ *<!--/ { flush(); next }
    /^#+ / { flush(); item = 0; add(($0 ~ /^# /) ? 51 : ($0 ~ /^## /) ? 38 : 25, 24); next }
    /^ *\|/ {
      flush(); item = 0
      if ($0 !~ /^[ |:-]+$/) add(24 * int((shown($0) + 113) / 114) + 13, row ? 0 : gap)
      row = 1; next
    }
    { row = 0 }
    /<img|!\[/ && shown($0) < 3 { flush(); item = 0; add(picture($0), gap); next }
    /^ *([-*+]|[0-9]+\.) / { flush(); top = item ? 4 : gap; item = 1; width = 110; text = shown($0); next }
    /^ *(---|\*\*\*) *$/ { flush(); item = 0; add(52, gap); next }
    item && /^ / { text += shown($0); next }
    { if (!text) { item = 0; top = gap; width = 115 } text += shown($0) }
    END { flush(); print int(y + 92) }
  ' - "$1"
}

while IFS= read -r f; do
  [ -n "$f" ] && [ -f "$f" ] || continue
  case "$(basename "$f")" in [Rr][Ee][Aa][Dd][Mm][Ee].md) ;; *) continue ;; esac
  dir="$(dirname "$f")"
  prefix="$(git -C "$dir" rev-parse --show-prefix 2>/dev/null)" && [ -z "$prefix" ] || continue
  owner="$(git -C "$dir" remote get-url origin 2>/dev/null |
    sed -E 's#^(https?://[^/]+/|[^@]+@[^:]+:)##; s#/.*##')"
  [ -z "$owner" ] || printf '%s\n' "$logins" | grep -qixF "$owner" || continue
  px="$(estimate "$f" "$dir")"
  [ -n "$px" ] && [ "$px" -gt 590 ] || continue
  case "$f" in "$HOME"/*) f="~/${f#"$HOME"/}" ;; esac
  echo "$f comes to about $px pixels on GitHub by an estimate from its text and pictures, and" \
    "the pages skill holds a whole README to 590, from the top of its tab bar to its last line at" \
    "1440x730, unless the user said this one may run longer. Load that skill if this session has" \
    "not, shorten the README to one screen, moving install steps and how it works to" \
    "src/installing.md or docs/, and after the push measure it in Chrome with the window sized" \
    "until window.innerWidth by window.innerHeight reads 1440x730." >&2
  exit 2
done < <(printf '%s\n' "$candidates" | sort -u)
