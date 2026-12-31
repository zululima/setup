#!/bin/zsh
# Deletes the build files that nothing has written to for 3 days, in ~/Projects, in the sessions'
# build folder ~/.cache/claude-builds and in Xcode's DerivedData. Run it outside the Bash sandbox,
# which hides running programs. With --list it prints the folders and deletes nothing.
#
# A folder counts as build files only by what its own tool leaves there, never by its name alone:
# Cargo's .rustc_info.json, Xcode's info.plist beside Build, or SwiftPM's and Gradle's folder next
# to the project file that makes it.

setopt null_glob no_unset
minutes=$((3 * 24 * 60))
roots=(~/Projects ~/.cache/claude-builds ~/Library/Developer/Xcode/DerivedData)
list=0
[[ ${1:-} == --list ]] && list=1

# Each running program's command line, its own files and the folder it works in.
running=$(ps -axo command= 2>/dev/null; lsof -nP -Fn -d txt,cwd 2>/dev/null | sed 's:$:/:')
[[ $running == *loginwindow* ]] || { print -u2 "cannot see running programs, nothing deleted"; exit 1 }

# What starts programs, at login, from the terminal or from Claude Code: a build folder that one of
# these names stays.
starters=$(cat ~/Library/LaunchAgents/*.plist ~/.claude/settings.json ~/.zshrc 2>/dev/null
  grep -rhIE '/(target|build|\.build|claude-builds|DerivedData)/' ~/bin ~/Misc/bin ~/.claude/hooks \
    ~/.claude/skills ~/.claude/mods ~/.claude/on-demand 2>/dev/null
  for link in ~/bin/*(@) ~/.local/bin/*(@) ~/Applications/*(@) /Applications/*(@); do readlink $link; done)

build_folders() {
  find $roots -maxdepth 9 \( -name node_modules -o -name .git -o -name .venv \) -prune -o \
    \( -type f \( -name .rustc_info.json -o -name info.plist \) \
    -o -type d \( -name .build -o -name build \) \) -print 2>/dev/null |
  while IFS= read -r hit; do
    parent=${hit:h}
    case ${hit:t} in
      .rustc_info.json) print -r -- $parent ;;
      info.plist) [[ -d $parent/Build ]] && grep -q WorkspacePath $hit && print -r -- $parent ;;
      .build) [[ -f $parent/Package.swift ]] && print -r -- $hit ;;
      build) [[ -f $parent/build.gradle || -f $parent/build.gradle.kts ]] && print -r -- $hit ;;
    esac
  # Sorted with a slash at the end, so a folder comes right before what lies inside it.
  done | sed 's:$:/:' | LC_ALL=C sort -u | sed 's:/$::'
}

freed=0
last=
for dir in ${(f)"$(build_folders)"}; do
  # A folder inside another one shares its fate.
  [[ -n $last && $dir == $last/* ]] && continue
  last=$dir
  [[ $dir == ${roots[1]}/*/* || $dir == ${roots[2]}/* || $dir == ${roots[3]}/* ]] || continue
  [[ -n $(find $dir -type f -mmin -$minutes -print -quit) ]] && continue

  short="~${dir#$HOME}"
  if [[ -n $(git -C $dir ls-files . 2>/dev/null | head -1) ]]; then
    print -r -- "kept, holds files Git tracks: $short"; continue
  fi
  if [[ $running == *$dir/* || $starters == *$dir/* || $starters == *$short/* ]]; then
    print -r -- "kept, a program runs from it: $short"; continue
  fi
  if [[ -n $(find $dir \( -name '*.xcarchive' -o -name '*.ipa' -o -name '*.aab' -o -name '*.dmg' -o -name '*.pkg' \) -print -quit) ]]; then
    print -r -- "kept, holds a release: $short"; continue
  fi

  size=$(du -xsk $dir | cut -f1)
  if (( ! list )); then
    rm -rf -- $dir
    [[ -e $dir ]] && { print -r -- "could not delete: $short"; continue }
  fi
  (( freed += size ))
  printf '%.1f GB  %s\n' $((size * 1024 / 1e9)) $short
done
(( list )) && word="would free" || word="freed"
printf '%s %.1f GB\n' $word $((freed * 1024 / 1e9))
