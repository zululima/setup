#!/bin/bash

# Moves what an archived desktop session left behind, its drafts folder to
# ~/.claude/archive/<task>/ and the ~/Downloads folder and files named after it
# to ~/Archive/<task>/, where Finder shows them, and rewrites the memory notes,
# background files, every task's handoff files and the prompt files still
# waiting in ~/Misc/claude-prompts that name an old path. The archive-files mod
# runs it whenever the desktop app rewrites its index of archived sessions.
# That index and the session records beside it are the app's own undocumented
# files, so an app update can stop this without an error; the log then shows no
# runs after an archive.
#
# A session's tasks are the ~/.claude/drafts/<task> folders its tool calls
# name. A task moves when files in its folder, in ~/Downloads/<task> or among
# ~/Downloads/<task>-* changed since the session began, the session did more
# than read them, and no session still open names it. One that an open session
# keeps in place is tried again on each later run, since the session that ends
# last may only have read it. The .origins file in each of the two folders notes
# where each of its entries came from.
#
# When the user unarchives a session, each task whose archived files it
# changed moves back to where .origins says, and the notes point back. An
# entry .origins does not name goes back by its place: a <task>-* or <task>.*
# file in ~/Archive/<task>/, or in the downloads/ folder that older archives
# kept in ~/.claude/archive/<task>/, to ~/Downloads, the rest of those folders
# to ~/Downloads/<task>/ and every other entry to ~/.claude/drafts/<task>/.
# Closed Chrome tabs stay closed.
#
# ~/.claude is synced between machines, so the app also holds records it
# imported from the other machine's transcripts. A record that started outside
# this machine's home, temp and removable-drive folders is such a one: it is
# skipped when archived. The app imports such records only when asked, so each
# machine also lists its own sessions as open or archived in
# ~/.claude/machine-sync/app-sessions/<machine>. A session of another machine
# counts as open while its list says so. One that no list names, such as a new
# or a terminal session, counts as open when it has a record here or its
# transcript changed within a day. The list of archives already handled is kept
# per machine, outside the synced folder.
#
# On macOS it also closes every Chrome tab that no session still open names,
# through Chrome's AppleScript, whose tab ids are the extension's: the tabs the
# archived session left and the user's own, such as one they signed in on. A
# tab is named when its id stands in a transcript changed since Chrome last
# started, a subagent's too, of a session the app has not archived or has no
# record of, such as a terminal session. When no tab would stay, the front
# window's active one stays open, so the extension keeps the window it connects
# through. Before the close, the Chrome half of ~/.claude/cookie-bridge takes
# those tabs out of their tab groups, so Chrome deletes each saved group instead
# of keeping it on the bookmarks bar, and after it loads a blank page in the tab
# that stays. No step shows or hides Chrome, sends it a
# key or opens a tab through AppleScript, which brings Chrome to the front.
#
# Then it deletes the saved groups closed before that, by a window closing,
# Chrome quitting or a session closing its own tabs: each closed group whose
# name starts with the extension's mark, an hourglass or a check mark, or with
# the minutes or hours the usage mod puts in a title, or is, less those and the
# emoji in front, the extension's default Claude or a title some session has or
# had. The title alone is not enough, since a record keeps only the last ten. An
# open session's closed group goes too: no session gets its group back, and
# chrome-tabs-lost.sh has it open its pages in a new one. Chrome has no
# API for saved groups and shows them only on a New Tab page's bookmarks bar,
# so the bridge opens a New Tab page, the group's chip is pressed through
# accessibility, which reopens its tabs without raising a window, and the
# bridge ungroups them before they close. It runs only while the screen is
# unlocked, Chrome is not in front and each Chrome window on screen lies under
# another app's, and the tab in view before gets the front back. Should Chrome
# come to the front anyway, the sweep turns itself off until the file
# groups-off in the state folder is deleted. Nor does it run during a call in
# Chrome. Groups may be left while an archived session had a Chrome tab group
# and no run has found the bar clear since, when the mod runs --groups once a
# minute, and an hour after the bar was last found clear, since Chrome quitting
# leaves groups with no archive, when it runs every ten minutes. After a run
# that left a group, the next one waits ten minutes. The file groups-skipped in
# the state folder holds why the last run that skipped the look did so.
#
#   archive-files.sh                          move for every session archived since the last run
#   archive-files.sh --files                  the same without a look at Chrome, for the tests
#   archive-files.sh --groups                 delete the groups left, if any, while Chrome is out of sight
#   archive-files.sh --dry-run <local_id>...  print what would move, close or delete for those sessions

set -u
PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin

sessions="$HOME/Library/Application Support/Claude/claude-code-sessions"
[ -d "$sessions" ] || sessions="${XDG_CONFIG_HOME:-$HOME/.config}/Claude/claude-code-sessions"
archive="$HOME/.claude/archive"
finished="$HOME/Archive"
state="$HOME/Library/Application Support/claude-archive-files"
[ -d "${state%/*}" ] || state="${XDG_STATE_HOME:-$HOME/.local/state}/claude-archive-files"
seen="$state/archived-sessions"
kept_tasks="$state/kept-tasks"
lists="$HOME/.claude/machine-sync/app-sessions"
log="$HOME/Library/Logs/claude-archive-files.log"
[ -d "${log%/*}" ] || log="${XDG_STATE_HOME:-$HOME/.local/state}/claude-archive-files.log"
dry= quiet= again= files_only=

# macOS records /tmp as /private/tmp, so the temp folders count resolved.
roots=$({
  echo "${HOME%/}"
  realpath -q "${TMPDIR:-/tmp}" /tmp
  [ -d /Volumes ] && echo /Volumes
  [ -d /run/media ] && echo "/run/media/$(id -un)"
} | jq -Rn '[inputs | select(length > 0)] | unique')
here='def foreign: (.cwd // "") as $c | any($roots[]; . as $r | $c == $r or ($c | startswith($r + "/"))) | not;'

say() {
  if [ -n "$dry" ]; then echo "$*"; else echo "$(date '+%F %T') $*" >>"$log"; fi
}

tool_inputs() {
  jq -r 'select(.type == "assistant") | .message.content[]? | select(.type == "tool_use")
    | .input | tostring' "$1" 2>/dev/null
}

transcript_of() {
  local cli
  cli=$(jq -r '.cliSessionId // empty' "$1")
  [ -n "$cli" ] || return 0
  find "$HOME/.claude/projects" -mindepth 2 -maxdepth 2 -name "$cli.jsonl" 2>/dev/null | head -1
}

# Each session's record, a JSON object a line. After a change of account the app
# keeps the old account's copy of a record, which nothing archives any more, so
# the copy last active counts, and an open one of two as old. Fails when a
# record is broken, and leaves that one out.
read_records() {
  local r pick='{cliSessionId, cwd, isArchived, at: (.lastActivityAt // 0), file: input_filename}'
  local newest='group_by(.cliSessionId // .file)[] | max_by([.at, .isArchived != true])'
  [ -e "$work/records" ] && return
  jq -cn "[inputs | $pick] | $newest" "$sessions"/*/*/local_*.json 2>/dev/null >"$work/records" && return
  for r in "$sessions"/*/*/local_*.json; do jq -c "$pick" "$r" 2>/dev/null; done | jq -cs "$newest" >"$work/records"
  return 1
}

# This machine's own list is named once, since a Mac's name changes with its
# network, and written only when it changed, since each write is synced.
list_sessions() {
  own_list="$lists/$(head -1 "$state/machine-name" 2>/dev/null || uname -n)"
  [ -n "$dry" ] && return
  [ -s "$state/machine-name" ] || echo "${own_list##*/}" >"$state/machine-name"
  read_records || return 0
  jq -r --argjson roots "$roots" "$here"' select(foreign | not) | select(.cliSessionId)
    | "\(.cliSessionId) \(if .isArchived == true then "archived" else "open" end)"' \
    "$work/records" >"$work/own-list" || return 0
  LC_ALL=C sort -u -o "$work/own-list" "$work/own-list"
  cmp -s "$work/own-list" "$own_list" && return
  mkdir -p "$lists"
  cp "$work/own-list" "$own_list.tmp" && mv "$own_list.tmp" "$own_list"
}

# The transcripts of the sessions not archived and their tool calls that name a
# drafts folder, read once per run.
open_transcripts() {
  local r t id cwd
  [ -n "${open_list:-}" ] && return
  open_list="$work/open"
  : >"$open_list"
  find "$lists" -type f ! -name '.*' ! -name '*.tmp' ! -path "$own_list" -exec cat {} + 2>/dev/null >"$work/listed"
  read_records
  jq -r --argjson roots "$roots" "$here"' select(.isArchived != true or foreign) | .file' "$work/records" >"$work/open-records"
  while IFS= read -r r; do
    # A turn here on an imported session means it goes on here, archived there or not.
    grep -qxF "$(jq -r 'select((.completedTurns // 0) == 0) | .cliSessionId // empty' "$r") archived" "$work/listed" && continue
    t=$(transcript_of "$r")
    [ -n "$t" ] && echo "$t" >>"$open_list"
  done <"$work/open-records"
  find "$HOME/.claude/projects" -mindepth 2 -maxdepth 2 -name '*.jsonl' >"$work/transcripts" 2>/dev/null
  sed -n 's|^\(.*\) open$|/\1.jsonl|p' "$work/listed" >"$work/listed-open"
  [ -s "$work/listed-open" ] && grep -F -f "$work/listed-open" "$work/transcripts" >>"$open_list"
  find "$HOME/.claude/projects" -mindepth 2 -maxdepth 2 -name '*.jsonl' -mmin -1440 2>/dev/null | while IFS= read -r t; do
    id=${t##*/} id=${id%.jsonl}
    grep -qF "$id " "$work/listed" && continue
    cwd=$(grep -m1 -o '"cwd":"[^"]*"' "$t" | head -1)
    [ -n "$cwd" ] && [ "$(jq -n --argjson roots "$roots" "$here {$cwd} | foreign")" = true ] && echo "$t"
  done >>"$open_list"
  sort -u -o "$open_list" "$open_list"
  mkdir -p "$work/open-calls"
  while IFS= read -r t; do
    calls_naming "$t" drafts/ | jq -r '.input | tostring' >"$work/open-calls/${t##*/}"
  done <"$open_list"
}

named_by_open_session() {
  local t
  open_transcripts
  while IFS= read -r t; do
    [ "$t" = "$current" ] && continue
    grep -qE "\.claude/drafts/$1([^A-Za-z0-9._-]|$)" "$work/open-calls/${t##*/}" && return 0
  done <"$open_list"
  return 1
}

# The tool calls in the transcript $1 on the lines that hold one of the other
# arguments, a JSON object each.
calls_naming() {
  local t=$1 p names=()
  shift
  for p; do names+=(-e "$p"); done
  grep -F "${names[@]}" "$t" 2>/dev/null |
    jq -c 'select(.type == "assistant") | .message.content[]? | select(.type == "tool_use")' 2>/dev/null
}

# Succeeds when each tool call in the transcript $1 that names the task $2 only
# reads it. A Bash call does when every part of it that names the task starts
# with a command that only prints and redirects nothing to a file. Whatever this
# cannot tell counts as a change.
only_reads() {
  calls_naming "$1" "drafts/$2" "Downloads/$2" | jq -en --arg task "$2" '
    def named: test("(\\.claude/drafts|Downloads)/" + $task + "(?![A-Za-z0-9_])");
    def unquoted: gsub("(?<q>[\"\u0027])(?<s>[^\"\u0027]*)\\k<q>"; if (.s | named) then .q + .s + .q else "" end);
    def prints: sub("^(do |then |else |! |\\{ |if |while )+"; "")
      | test("^(cat|ls|head|tail|grep|rg|wc|stat|du|diff|cmp|cut|tree|file|realpath|jq|sed -n|find|test|\\[) ")
        and (test(">|^find .* -(delete|exec|execdir|ok|okdir|fprint[0f]?|fls)\\b|^sed .* (-[A-Za-z]*i|--in-place)") | not);
    def reads:
      if .name == "Read" or .name == "Grep" or .name == "Glob" then true
      elif .name == "Bash" then .input.command // "" | gsub("\\\\\n"; " ") | unquoted
        | gsub("[0-9&]?>>? ?/dev/null|2>&1"; "")
        | (test("\\bxargs\\b") | not) and ([splits("[;|&\n()`]+") | select(named) | ltrimstr(" ") | gsub("^\\s+"; "")] | all(prints))
      else false end;
    all(inputs | select(.input | tostring | named); reads)' >/dev/null 2>&1
}

# A handoff's time moves on by one second only, since a task whose files
# changed during a session moves with that session. The litteroi skill writes to
# ~/Downloads/litteroi and ~/.claude/drafts/litteroi/shared-pdfs again after a
# move, so only paths of files in them change.
rewrite_notes() {
  local old=$1 new=$2 end='(?![A-Za-z0-9_-]|\.[A-Za-z0-9._-])' f
  case $old in
    "$HOME/Downloads/litteroi" | "$HOME/.claude/drafts/litteroi/shared-pdfs") end='(?=/[A-Za-z0-9_-])' ;;
    "$HOME/.claude/drafts/litteroi") end='(?!/shared-pdfs/?(?![A-Za-z0-9_/-]|\.[A-Za-z0-9]))'"$end" ;;
  esac
  grep -lF -e "~/${old#"$HOME"/}" -e "$old" \
    "$HOME"/.claude/projects/*/memory/*.md "$HOME"/.claude/rules/*.md "$HOME"/.claude/about-me/*.md \
    "$HOME"/.claude/machine-setups/*.md "$HOME"/.claude/*.md \
    "$HOME"/.claude/{archive,drafts}/{*,*/*}/handoff*.md \
    "$HOME"/Misc/claude-prompts/{mac,pending,started}/*.md /dev/null 2>/dev/null | while IFS= read -r f; do
    [ "$f" != "$HOME/.claude/CLAUDE.md" ] || continue
    cp -p "$f" "$work/note"
    END="$end" OLD="~/${old#"$HOME"/}" NEW="~/${new#"$HOME"/}" perl -pi -e 's{\Q$ENV{OLD}\E$ENV{END}}{$ENV{NEW}}g' "$f"
    END="$end" OLD="$old" NEW="$new" perl -pi -e 's{\Q$ENV{OLD}\E$ENV{END}}{$ENV{NEW}}g' "$f"
    if cmp -s "$f" "$work/note"; then
      touch -r "$work/note" "$f"
      continue
    fi
    case $f in
      "$HOME"/.claude/archive/* | "$HOME"/.claude/drafts/*)
        perl -e 'my @t = stat $ARGV[0]; utime $t[8], $t[9] + 1, $ARGV[1]' "$work/note" "$f" ;;
    esac
    say "  rewrote ${f/#$HOME/~}"
  done
}

move_task() {
  local task=$1 since=$2 drafts="$HOME/.claude/drafts/$1" dest="$archive/$1" shared="$HOME/Downloads/$1"
  local kept="$finished/$1" files=() f e changed= folder=
  shopt -s nullglob dotglob
  for f in "$HOME/Downloads/$task"-* "$HOME/Downloads/$task".*; do
    [ -f "$f" ] && [ -n "$(find "$f" -mmin "-$since")" ] && files+=("$f")
  done
  # The folder itself counts: a file moved in keeps its own older time.
  [ -d "$shared" ] && [ -n "$(find "$shared" -mmin "-$since" | head -1)" ] && folder=1
  [ -d "$drafts" ] && [ -n "$(find "$drafts" -type f -mmin "-$since" | head -1)" ] && changed=1
  if [ -z "$changed" ] && [ -z "$folder" ] && [ ${#files[@]} -eq 0 ]; then
    [ -n "$again" ] || say "  $task: nothing this session changed"
    return
  fi
  if named_by_open_session "$task"; then
    [ -n "$again" ] || say "  $task: kept, a session still open names it"
    [ -n "$dry" ] || printf '%s\t%s\n' "$task" "$(($(date +%s) - since * 60))" >>"${again:-$kept_tasks}"
    return
  fi
  if [ -n "$dry" ]; then
    [ -d "$drafts" ] && say "  $task: would move ${drafts/#$HOME/~} to ${dest/#$HOME/~}"
    [ -n "$folder" ] && say "  $task: would move ${shared/#$HOME/~} to ${kept/#$HOME/~}"
    for f in ${files[@]+"${files[@]}"}; do say "  $task: would move ${f/#$HOME/~} to ${kept/#$HOME/~}/"; done
    return
  fi
  mkdir -p "$archive"
  if [ -d "$drafts" ]; then
    if [ -e "$dest" ]; then
      for e in "$drafts"/*; do
        to=$(place "$e" "$dest")
        origin "$dest" "$to" "$e"
        [ "$to" = "$dest/${e##*/}" ] || rewrite_notes "$e" "$to"
      done
      rmdir "$drafts"
    else
      mv "$drafts" "$dest"
      for e in "$dest"/*; do origin "$dest" "$e" "$drafts/${e##*/}"; done
    fi
    say "  $task: moved ${drafts/#$HOME/~} to ${dest/#$HOME/~}"
    rewrite_notes "$drafts" "$dest"
  fi
  if [ -n "$folder" ]; then
    mkdir -p "$kept"
    for e in "$shared"/*; do
      to=$(place "$e" "$kept")
      origin "$kept" "$to" "$e"
      [ "$to" = "$kept/${e##*/}" ] || rewrite_notes "$e" "$to"
    done
    rmdir "$shared"
    say "  $task: moved ${shared/#$HOME/~} to ${kept/#$HOME/~}"
    rewrite_notes "$shared" "$kept"
  fi
  for f in ${files[@]+"${files[@]}"}; do
    mkdir -p "$kept"
    to=$(place "$f" "$kept")
    origin "$kept" "$to" "$f"
    say "  $task: moved ${f/#$HOME/~} to ${to/#$HOME/~}"
    rewrite_notes "$f" "$to"
  done
}

# Notes in the .origins file of the folder $1 that its entry $2 came from the
# path $3.
origin() {
  printf '%s\t%s\n' "${2#"$1"/}" "~/${3#"$HOME"/}" >>"$1/.origins"
}

# Moves a task back from the archive for a session the user unarchived.
restore_task() {
  local task=$1 dest="$archive/$1" kept="$finished/$1" drafts="$HOME/.claude/drafts/$1" shared="$HOME/Downloads/$1"
  local e base rel from to name to_drafts= to_shared= from_kept= from_old=
  shopt -s nullglob dotglob
  for e in "$dest"/* "$dest"/downloads/* "$kept"/*; do
    base=$dest
    [ "${e#"$kept"/}" != "$e" ] && base=$kept
    rel=${e#"$base"/}
    case $base:$rel in "$dest:downloads" | *:.origins) continue ;; esac
    from=
    [ -f "$base/.origins" ] && from=$(awk -F'\t' -v r="$rel" '$1 == r { o = $2 } END { print o }' "$base/.origins")
    if [ -z "$from" ]; then
      name=${e##*/}
      [ "$base" = "$kept" ] && rel=downloads/$rel
      case $rel in
        downloads/"$task"-* | downloads/"$task".*) if [ -f "$e" ]; then from="~/Downloads/$name"; else from="~/Downloads/$task/$name"; fi ;;
        downloads/*) from="~/Downloads/$task/$name" ;;
        *) from="~/.claude/drafts/$task/$name" ;;
      esac
    fi
    if [ "$base" = "$kept" ]; then from_kept=1; elif [ "${rel%%/*}" = downloads ]; then from_old=1; fi
    from="$HOME/${from#\~/}"
    mkdir -p "${from%/*}"
    to=$(place "$e" "${from%/*}" "${from##*/}")
    rewrite_notes "$e" "$to"
    case ${from%/*} in
      "$drafts") to_drafts=1 ;;
      "$shared") to_shared=1 ;;
      *) say "  $task: moved ${e/#$HOME/~} back to ${to/#$HOME/~}" ;;
    esac
    [ "$to" = "$from" ] || say "  $task: ${from/#$HOME/~} was taken, so it went back as ${to##*/}"
  done
  if [ -n "$to_shared" ]; then
    if [ -n "$from_kept" ]; then
      say "  $task: moved ${kept/#$HOME/~} back to ${shared/#$HOME/~}"
      rewrite_notes "$kept" "$shared"
    fi
    if [ -n "$from_old" ]; then
      say "  $task: moved ${dest/#$HOME/~}/downloads back to ${shared/#$HOME/~}"
      rewrite_notes "$dest/downloads" "$shared"
    fi
  fi
  if [ -n "$to_drafts" ]; then
    say "  $task: moved ${dest/#$HOME/~} back to ${drafts/#$HOME/~}"
    rewrite_notes "$dest" "$drafts"
  fi
  rm -f "$dest/.origins" "$kept/.origins"
  rmdir "$dest/downloads" 2>/dev/null
  if [ -d "$kept" ]; then rmdir "$kept" 2>/dev/null || say "  $task: ${kept/#$HOME/~} still holds files"; fi
  if [ -d "$dest" ]; then rmdir "$dest" 2>/dev/null || say "  $task: ${dest/#$HOME/~} still holds files"; fi
}

# Moves $1 into the folder $2 as the name $3, or its own, numbering the name
# when the folder holds it already, as render-2.html, and prints where it went.
place() {
  local name=${3:-${1##*/}} stem ext n=2 to
  stem=$name ext=
  if [ -f "$1" ] && [[ $name == ?*.* ]]; then
    stem=${name%.*} ext=.${name##*.}
  fi
  to="$2/$name"
  while [ -e "$to" ]; do
    to="$2/$stem-$n$ext"
    n=$((n + 1))
  done
  mv "$1" "$to"
  echo "$to"
}

# Takes the tabs whose ids stdin lists out of their tab groups through the
# Chrome half of ~/.claude/cookie-bridge, since Chrome keeps a group saved when
# its last tab closes and deletes it when its last tab leaves the group.
ungroup() {
  local sock="$HOME/.claude/cookie-bridge/run/chrome.sock" ids
  ids=$(paste -sd, -)
  [ -S "$sock" ] && [ -n "$ids" ] || return 0
  printf '{"ungroup":[%s]}\n' "$ids" | nc -U -w 2 "$sock" >/dev/null 2>&1 && sleep 1
}

# Loads about:blank in the tab whose id $1 gives, once it is its window's last,
# through the bridge's close, which keeps such a tab at a blank page, and
# succeeds only when Chrome then shows that tab blank.
blank() {
  local sock="$HOME/.claude/cookie-bridge/run/chrome.sock"
  [ -S "$sock" ] && [ -n "$1" ] || return 1
  printf '{"close":[%s]}\n' "$1" | nc -U -w 2 "$sock" >/dev/null 2>&1 || return 1
  sleep 1
  [ "$(osascript - "$1" 2>/dev/null <<'EOF'
on run argv
  set n to (item 1 of argv) as integer
  tell application "Google Chrome"
    repeat with w in windows
      set found to (tabs of w whose id is n)
      if found is not {} then return URL of item 1 of found
    end repeat
  end tell
  return ""
end run
EOF
)" = about:blank ]
}

# Closes every Chrome tab no session still open names. $1 lists the local ids
# of the sessions archived, a line each.
close_tabs() {
  local chrome started act url host line
  chrome=$(pgrep -x 'Google Chrome' | head -1)
  [ -n "$chrome" ] || return 0
  started=$(LC_ALL=C date -j -f '%a %b %e %T %Y' "$(LC_ALL=C ps -o lstart= -p "$chrome" | sed 's/ *$//')" +%s) || return 0
  touch -t "$(date -r "$started" +%Y%m%d%H%M.%S)" "$work/chrome-start"
  # Each tab's id, whether it is its window's active one, and its URL, front window first.
  osascript >"$work/tabs" 2>/dev/null <<'EOF' || return 0
set sep to character id 9
set out to ""
tell application "Google Chrome"
  repeat with w in windows
    set a to id of active tab of w
    repeat with t in tabs of w
      set out to out & (id of t) & sep & (a = (id of t)) & sep & (URL of t) & linefeed
    end repeat
  end repeat
end tell
return out
EOF
  cut -f1 "$work/tabs" | grep -E '^[0-9]+$' >"$work/ids"
  [ -s "$work/ids" ] || return 0
  jq -r --rawfile ids "$1" --argjson roots "$roots" "$here"'($ids | split("\n")) as $a
    | select(foreign | not) | select(.isArchived == true or ((.sessionId // "") | IN($a[]))) | .cliSessionId // empty' \
    "$sessions"/*/*/local_*.json 2>/dev/null | sed 's|^|/|' >"$work/gone"
  find "$HOME/.claude/projects" -name '*.jsonl' -newer "$work/chrome-start" | grep -vF -f "$work/gone" |
    tr '\n' '\0' | xargs -0 grep -ohwF -f "$work/ids" 2>/dev/null | sort -u >"$work/held"
  awk -F'\t' -v heldfile="$work/held" '
    BEGIN { while ((getline id < heldfile) > 0) held[id] }
    NF < 3 { next }
    $1 in held { kept = 1; next }
    { doomed[++n] = $1; url[$1] = $3 }
    front == "" && $2 == "true" { front = $1 }
    END {
      for (i = 1; i <= n; i++) {
        id = doomed[i]
        print ((!kept && id == front) ? "keep" : "close") " " id
      }
    }' "$work/tabs" >"$work/plan"
  [ -s "$work/plan" ] || return 0
  [ -n "$dry" ] || cut -d' ' -f2 "$work/plan" | ungroup
  # shellcheck disable=SC2046
  osascript - "${dry:+list}" $(cat "$work/plan") <<'EOF' 2>/dev/null | while IFS= read -r line; do
on run argv
  set listOnly to item 1 of argv is "list"
  set out to ""
  tell application "Google Chrome"
    repeat with i from 2 to count of argv by 2
      set act to item i of argv
      set n to (item (i + 1) of argv) as integer
      repeat with w in windows
        set found to (tabs of w whose id is n)
        if found is not {} then
          set out to out & act & " " & (URL of item 1 of found) & linefeed
          if act is "close" and not listOnly then close item 1 of found
          exit repeat
        end if
      end repeat
    end repeat
  end tell
  return out
end run
EOF
    [ -n "$line" ] || continue
    act=${line%% *} url=${line#* }
    host=${url#*://} host=${host%%/*}
    [ -n "$host" ] || host=${url%%:*}
    case $act$dry in
      close) say "closed a Chrome tab on $host" ;;
      close1) say "would close a Chrome tab on $host" ;;
      keep)
        if [ "$url" = about:blank ]; then
          say "left the last Chrome tab, already blank, open out of its group"
        elif blank "$(awk '$1 == "keep" { print $2 }' "$work/plan")"; then
          say "left the last Chrome tab open out of its group, blank now, it was on $host"
        else
          say "left the last Chrome tab, on $host, open out of its group, and could not blank it"
        fi ;;
      keep1)
        if [ "$url" = about:blank ]; then
          say "would leave the last Chrome tab, already blank, open out of its group"
        else
          say "would leave the last Chrome tab open out of its group, blanking it, it is on $host"
        fi ;;
    esac
  done
}

# Prints a line for each group it deletes or keeps, "clean" once the bar holds
# no group left to delete, "skip: why" when it could not look, and "stop: why"
# when Chrome came to the front, which turns the sweep off.
delete_groups() {
  skipped() {
    [ -n "$dry" ] || echo "$1" >"$state/groups-skipped"
    [ -n "$quiet" ] || say "Chrome tab groups: skipped, $1"
  }
  local line sock="$HOME/.claude/cookie-bridge/run/chrome.sock"
  pgrep -x 'Google Chrome' >/dev/null || return 0
  [ -n "$dry" ] || [ ! -e "$state/groups-off" ] || return 0
  [ -S "$sock" ] || sock=
  if [ -z "$dry" ] && echo '{"tool_name":"mcp__claude-in-chrome__tabs_create_mcp"}' |
    "$HOME/.claude/hooks/no-tab-during-call.sh" 2>/dev/null | grep -q '"deny"'; then
    skipped "a call is on in Chrome"
    return 0
  fi
  jq -n '[inputs | .title, .previousTitles[]? | strings]' "$sessions"/*/*/local_*.json >"$work/titles" 2>/dev/null || return 0
  osascript -l JavaScript - "${dry:+list}" "$work/titles" "$sock" <<'EOF' 2>&1 | while IFS= read -r line; do
ObjC.import('AppKit');
ObjC.import('CoreGraphics');
function run(argv) {
  const listOnly = argv[0] === 'list';
  const titles = JSON.parse($.NSString.stringWithContentsOfFileEncodingError(argv[1], $.NSUTF8StringEncoding, null).js);
  const sock = argv[2];
  const core = s => s.replace(/^[^\p{L}\p{N}]+/u, '').replace(/^\d+[mh] /, '').trim();
  const ours = new Set(titles.map(core).concat('Claude'));
  let locked = null;
  try { locked = ObjC.castRefToObject($.CGSessionCopyCurrentDictionary()).objectForKey('CGSSessionScreenIsLocked'); } catch (e) {}
  if (locked && !locked.isNil() && locked.js) return 'skip: the screen is locked';
  const apps = $.NSRunningApplication.runningApplicationsWithBundleIdentifier('com.google.Chrome');
  const procs = Application('System Events').processes.whose({ name: 'Google Chrome' })();
  if (apps.count === 0 || procs.length === 0) return '';
  const app = apps.objectAtIndex(0);
  const p = procs[0];
  // The run loop has to run, or what NSRunningApplication reports goes stale.
  const pump = () => $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.05));
  const nm = k => { try { return k.name() || k.title() || k.description() || ''; } catch (e) { return ''; } };
  const sub = w => { try { return w.subrole(); } catch (e) { return ''; } };
  const role = k => { try { return k.role(); } catch (e) { return ''; } };
  // A page's own tree can hold thousands of elements, and the bar is outside it.
  const find = (el, pred, d) => {
    if (d > 12) return null;
    let ks; try { ks = el.uiElements(); } catch (e) { return null; }
    for (const k of ks) {
      if (pred(k)) return k;
      if (role(k) === 'AXWebArea') continue;
      const f = find(k, pred, d + 1);
      if (f) return f;
    }
    return null;
  };
  // Walking the window's tree takes seconds, so the bar found is kept while it is there.
  let found = null;
  const bar = () => {
    if (found && nm(found) === 'Saved Tab Groups') return found;
    found = null;
    for (const w of p.windows()) {
      if (sub(w) !== 'AXStandardWindow') continue;
      try { if (w.attributes['AXMinimized'].value()) continue; } catch (e) {}
      const b = find(w, k => nm(k) === 'Saved Tab Groups', 0);
      if (b) return (found = b);
    }
    return null;
  };
  const buttons = () => { const b = bar(); return b ? b.uiElements() : []; };
  const groupOf = n => { const m = n.match(/^(.*) group - Closed$/); return m ? core(m[1]) : null; };
  const label = n => n.replace(/ group - Closed$/, '').replace(/^[^\p{L}\p{N}#]+/u, '').trim();
  const marked = /^[^\p{L}\p{N}]*([⌛✅]|\d+[mh] )/u;
  const doomed = n => { const g = groupOf(n); return g !== null && (marked.test(n) || ours.has(g)); };
  const count = g => buttons().filter(k => groupOf(nm(k)) === g).length;
  if (listOnly) {
    if (!bar()) return 'skip: no window shows the bookmarks bar';
    return buttons().map(nm).filter(doomed).map(n => 'would delete the Chrome tab group ' + label(n)).join('\n');
  }
  if (!sock) return 'skip: the Cookie bridge in Chrome is not connected';

  // Null while no Chrome window shows: each lies wholly under one opaque
  // window of another app, or Chrome is hidden.
  const inView = () => {
    pump();
    if (app.active) return 'Chrome is in front';
    const list = ObjC.castRefToObject($.CGWindowListCopyWindowInfo(
      $.kCGWindowListOptionOnScreenOnly | $.kCGWindowListExcludeDesktopElements, 0));
    const above = [];
    for (let i = 0; i < list.count; i++) {
      const w = list.objectAtIndex(i);
      if (w.objectForKey('kCGWindowLayer').js !== 0) continue;
      const b = w.objectForKey('kCGWindowBounds');
      const r = { x: b.objectForKey('X').js, y: b.objectForKey('Y').js, w: b.objectForKey('Width').js, h: b.objectForKey('Height').js };
      if (w.objectForKey('kCGWindowOwnerPID').js === app.processIdentifier) {
        if (r.w < 100 || r.h < 100 || w.objectForKey('kCGWindowAlpha').js === 0) continue;
        if (!above.some(a => a.x <= r.x && a.y <= r.y && a.x + a.w >= r.x + r.w && a.y + a.h >= r.y + r.h)) return 'a Chrome window is in view';
      } else if (w.objectForKey('kCGWindowAlpha').js === 1) {
        above.push(r);
      }
    }
    return null;
  };
  let why = inView();
  if (why) return 'skip: ' + why;
  const front = $.NSWorkspace.sharedWorkspace.frontmostApplication;
  const sa = Application.currentApplication();
  sa.includeStandardAdditions = true;
  const q = s => "'" + s.replace(/'/g, "'\\''") + "'";
  const bridge = msg => { try { sa.doShellScript('printf "%s\\n" ' + q(JSON.stringify(msg)) + ' | nc -U -w 2 ' + q(sock)); } catch (e) {} };
  const chrome = Application('Google Chrome');
  const win = chrome.windows().find(w => { try { return w.mode() === 'normal' && !w.minimized(); } catch (e) { return false; } });
  if (!win) return 'skip: Chrome has no window to show the bookmarks bar in';
  // Chrome's AppleScript gives ids as strings, and the bridge takes numbers.
  const allIds = () => chrome.windows().flatMap(w => { try { return w.tabs.id().map(Number); } catch (e) { return []; } });
  const added = before => allIds().filter(id => !before.includes(id));
  const waitAdded = (before, seconds) => {
    for (let i = 0; i < seconds * 4; i++) { const n = added(before); if (n.length) return n; delay(0.25); }
    return [];
  };
  const close = id => chrome.windows().forEach(w => { try { w.tabs.byId(id).close(); } catch (e) {} });
  const was = Number(win.activeTab.id());
  let made = null;
  if (!/^chrome:\/\/newtab/.test(win.activeTab.url())) {
    const before = allIds();
    bridge({ newtab: Number(win.id()) });
    const n = waitAdded(before, 3);
    if (n.length !== 1) { n.forEach(close); return 'skip: the Cookie bridge opened no New Tab page'; }
    made = n[0];
  }
  // Only a New Tab page shows the saved groups on the bookmarks bar.
  const showBar = () => {
    if (made !== null) bridge({ front: made });
    for (let i = 0; i < 12 && !bar(); i++) delay(0.25);
    return bar();
  };
  const restore = () => {
    bridge({ front: was });
    if (made !== null) close(made);
    pump();
    if (app.active && !front.isNil()) front.activateWithOptions(0);
  };

  const sweep = () => {
    if (!showBar()) return ['skip: no window shows the bookmarks bar'];
    const out = [];
    // A group passed over this run: left to the next run.
    const passed = new Set();
    let unsure = false;
    for (let round = 0; round < 30; round++) {
      const btn = buttons().find(k => doomed(nm(k)) && !passed.has(groupOf(nm(k))));
      if (!btn) break;
      const name = groupOf(nm(btn));
      const shown = label(nm(btn));
      const before = count(name);
      why = inView();
      if (why) { out.push('skip: ' + why); return out; }
      const tabs = allIds();
      // Reopening a closed group from its chip raises no window, unlike its menu.
      btn.actions['AXPress'].perform();
      waitAdded(tabs, 5);
      delay(0.5);
      const reopened = added(tabs);
      pump();
      if (app.active) {
        if (!front.isNil()) front.activateWithOptions(0);
        reopened.forEach(close);
        out.push('stop: Chrome came to the front when the chip of ' + shown + ' was pressed');
        return out;
      }
      if (reopened.length === 0) {
        passed.add(name);
        unsure = true;
        out.push('left the Chrome tab group ' + shown + ' for the next run, its chip opened no tab');
        continue;
      }
      bridge({ ungroup: reopened });
      delay(1);
      reopened.forEach(close);
      if (!showBar() || count(name) >= before) {
        passed.add(name);
        unsure = true;
        out.push('left the Chrome tab group ' + shown + ' for the next run, it was still there after the ungroup');
        continue;
      }
      out.push('deleted the Chrome tab group ' + shown);
    }
    if (!unsure && bar() && !buttons().some(k => doomed(nm(k)))) out.push('clean');
    return out;
  };

  try { return sweep().join('\n'); } finally { restore(); }
}
EOF
    case $line in
      '') ;;
      clean) [ -n "$dry" ] || { rm -f "$state/groups-pending"; touch "$state/groups-swept"; } ;;
      skip:*) skipped "${line#skip: }" ;;
      stop:*) touch "$state/groups-off"; say "Chrome tab groups: sweep turned off, ${line#stop: }" ;;
      left*) touch "$state/groups-tried"; say "$line" ;;
      *) say "$line" ;;
    esac
  done
}

handle() {
  local record=$1 t task
  t=$(transcript_of "$record")
  current=$t
  say "$(jq -r '.title // .sessionId' "$record")"
  if [ "$(jq -r --argjson roots "$roots" "$here"' foreign' "$record")" = true ]; then
    say "  skipped, started in $(jq -r '.cwd // "an unknown folder"' "$record"), outside this machine's home, temp and removable-drive folders"
    return
  fi
  if [ -z "$dry" ] && [ -n "$(jq -r '.chromeTabGroupId // empty' "$record")" ]; then
    touch "$state/groups-pending"
  fi
  if [ -z "$t" ]; then
    say "  no transcript on this machine"
    return
  fi
  for task in $(tasks_of "$t"); do
    [ -f "$HOME/.claude/drafts/$task" ] && continue
    if only_reads "$t" "$task"; then
      say "  $task: only read by this session"
    else
      move_task "$task" "$(minutes_since "$record")"
    fi
  done
}

# Tries each task again that an open session kept in place on an earlier run.
retry_kept() {
  local task from
  [ -s "$kept_tasks" ] || return 0
  LC_ALL=C sort -t"$(printf '\t')" -k1,1 -k2,2n "$kept_tasks" | awk -F'\t' '!($1 in had) { had[$1]; print }' >"$work/kept"
  again="$work/still-kept" current=
  : >"$again"
  while IFS="$(printf '\t')" read -r task from <&3; do
    move_task "$task" "$((($(date +%s) - from) / 60))"
  done 3<"$work/kept"
  cp "$again" "$kept_tasks"
  again=
}

unarchived() {
  local record=$1 t task
  [ "$(jq -r --argjson roots "$roots" "$here"' .isArchived != true and (foreign | not)' "$record")" = true ] || return 0
  t=$(transcript_of "$record")
  say "$(jq -r '.title // .sessionId' "$record"), unarchived"
  if [ -z "$t" ]; then
    say "  no transcript on this machine"
    return
  fi
  for task in $(tasks_of "$t"); do
    [ -d "$archive/$task" ] || [ -d "$finished/$task" ] || continue
    if [ -z "$(find "$archive/$task" "$finished/$task" -type f ! -name .origins -mmin "-$(minutes_since "$record")" 2>/dev/null | head -1)" ]; then
      say "  $task: left in the archive, nothing in it changed during this session"
      continue
    fi
    restore_task "$task"
  done
}

# A task folder's name has no dot, a working file's in drafts has its extension.
tasks_of() {
  tool_inputs "$1" | grep -oE '\.claude/drafts/[A-Za-z0-9_-][A-Za-z0-9._-]*' | sed 's|.*/||' | grep -v '\.' | sort -u
}

minutes_since() {
  echo $(( ($(date +%s) - $(jq -r '(.createdAt // 0) / 1000 | floor' "$1")) / 60 + 2 ))
}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if [ "${1:-}" = --dry-run ]; then
  dry=1
  shift
  list_sessions
  for id in "$@"; do
    for record in "$sessions"/*/*/"$id".json; do
      [ -f "$record" ] && handle "$record"
    done
  done
  printf '%s\n' "$@" >"$work/given"
  close_tabs "$work/given"
  delete_groups
  exit 0
fi

lock="$state/lock"
mkdir -p "$state"
groups_left() {
  [ -e "$state/groups-pending" ] || [ -z "$(find "$state/groups-swept" -mmin -60 2>/dev/null)" ]
}

if [ "${1:-}" = --groups ]; then
  touch "$state/groups-checked"
  [ "$(uname -s)" = Darwin ] && groups_left || exit 0
  [ -z "$(find "$state/groups-tried" -mmin -10 2>/dev/null)" ] || exit 0
  mkdir "$lock" 2>/dev/null || exit 0
  trap 'rm -rf "$work"; rmdir "$lock"' EXIT
  quiet=1
  delete_groups
  exit 0
fi

[ "${1:-}" = --files ] && files_only=1

locked=
for _ in $(seq 60); do
  mkdir "$lock" 2>/dev/null && locked=1 && break
  [ -n "$(find "$lock" -maxdepth 0 -mmin +10 2>/dev/null)" ] && rmdir "$lock"
  sleep 1
done
[ -n "$locked" ] || exit 0
trap 'rm -rf "$work"; rmdir "$lock"' EXIT

# The list used to sit in the synced folder, where it may hold the other
# machine's ids by now; this machine's own archives stand in for it then.
old="$archive/.archived-sessions"
if [ ! -f "$seen" ] && [ -f "$old" ]; then
  jq -r '.archived[]' "$sessions"/*/*/archived-sessions.idx 2>/dev/null | sort -u >"$work/all"
  if comm -23 "$old" "$work/all" | grep -q .; then cp "$work/all" "$seen"; else cp "$old" "$seen"; fi
  rm -f "$old"
fi

list_sessions
: >"$work/now"
for idx in "$sessions"/*/*/archived-sessions.idx; do
  [ -f "$idx" ] || continue
  jq -r '.archived[]' "$idx" | sort >"$work/ids"
  cat "$work/ids" >>"$work/now"
  [ -f "$seen" ] || continue
  for id in $(comm -13 "$seen" "$work/ids"); do
    [ -f "${idx%/*}/$id.json" ] || continue
    [ -n "$files_only" ] || touch "$state/tabs-pending"
    handle "${idx%/*}/$id.json"
    # The mod stops a run after 3 minutes, and the next one goes on from here.
    echo "$id" | sort -u -o "$seen" - "$seen"
  done
done
sort -u -o "$work/now" "$work/now"
if [ -f "$seen" ]; then
  for id in $(comm -23 "$seen" "$work/now"); do
    for record in "$sessions"/*/*/"$id".json; do
      [ -f "$record" ] && unarchived "$record"
    done
  done
fi
cp "$work/now" "$seen"
if [ -e "$state/tabs-pending" ] && [ -z "$files_only" ]; then
  close_tabs "$work/now"
  rm -f "$state/tabs-pending"
  groups_left && delete_groups
fi
retry_kept
