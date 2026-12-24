#!/usr/bin/env bash

# Claude Code hook for PreToolUse, PostToolUse and PostToolUseFailure on Bash,
# Edit, Write and MultiEdit. Several sessions edit the published files of
# ~/Projects/setup at once, so this records the changes each one makes, and
# sync.sh --commit commits only the calling session's. Before a call it writes
# each published file the call may change into the checkout's object store:
# the file an Edit or Write names, and for Bash each one that the command or
# the text of a script in it names, and the ones reflow.sh rewraps. A change
# that no word of a call names, such as the user's own edit during a test run
# of another project, goes to no session. A command that runs sync.sh gets
# none, since a peer's edit during its push would count as this session's, and
# nor does one run in the background. After the call, failed or not, each of
# them that changed adds a line "<before> <after> <path>" of blob ids to
# .git/own-hunks/<session> in the checkout, unless sync.sh installed it or a
# pull rewrote it meanwhile. A published file is one the checkout tracks,
# PROMPTS.md aside, watched in the configuration directory when the mirrored
# list in sync.sh names it and in the checkout otherwise, where an Edit or
# Write of either copy counts. An edit made by a subagent also adds "<after>
# <agent id> <path>" to agents/<session>, by which own-edits-committed.sh knows
# a running helper's edits from the session's own. Records and snapshots left
# for 14 days are dropped. Anything missing lets the call through without a
# word.
#
# Other sessions' edits land while a call runs, above all a long one such as a
# test run, and its before and after would hold them too. So each line also
# goes to pending/<session>.<call>.seen of every call of another session that
# watches the file and still runs, and a call leaves out of its own line the
# edits that reached it so, those that start where its change starts or end
# where it ends, in turn. A failed Edit or Write wrote nothing and adds no
# line, and a successful one whose whole change such edits account for keeps
# it, since it did write. The snapshot before a call and the lines after it
# take .git/own-hunks/lock, so a line reaches a call whole or not at all.
# Edits that still mix, from two calls changing one file at once, stop
# sync.sh --commit, which refuses a version that holds an edit another
# session recorded.

set -u

config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
checkout="$HOME/Projects/setup"
store="$checkout/.git/own-hunks"
installs="$checkout/.git/sync-installed.log"
sync="$checkout/src/sync.sh"
[ -f "$sync" ] || sync="$checkout/sync.sh"
[ -d "$checkout/.git" ] && [ -f "$sync" ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

event="" session="" call="" agent="" scope="" target="" command=""
{
  IFS= read -r event
  IFS= read -r session
  IFS= read -r call
  IFS= read -r agent
  IFS= read -r scope
  IFS= read -r target
  IFS= read -r -d '' command
} < <(jq -r '
  (.tool_input.command // "") as $c
  | .hook_event_name // "",
    .session_id // "",
    .tool_use_id // "",
    .agent_id // "",
    (if .tool_name == "Bash" then
       if .tool_input.run_in_background == true
         or ($c | test("(^|[;&|(\\n])\\s*(\\w+=\\S*\\s+|(bash|sh|zsh|exec|time|nohup|env)\\s+)*[\"\\x27]?([^\\s;&|()<>]*/)?sync\\.sh[\"\\x27]?([\\s;&|)]|$)"))
       then "none"
       elif ($c | test("reflow\\.sh")) then "reflow"
       else "named" end
     elif .tool_name == "Edit" or .tool_name == "Write" or .tool_name == "MultiEdit" then "target"
     else "none" end),
    .tool_input.file_path // "",
    $c
' 2>/dev/null)
case "$session" in "" | *[^A-Za-z0-9_-]*) exit 0 ;; esac
case "$call" in "" | *[^A-Za-z0-9_-]*) exit 0 ;; esac
case "$agent" in *[^A-Za-z0-9_-]*) agent="" ;; esac
[ -z "$agent" ] || mkdir -p "$store/agents" 2>/dev/null
pending="$store/pending/$session.$call"

# Prints "<path>\t<file>" for each published path and the copy of it watched.
published() {
  git -C "$checkout" -c core.quotePath=false ls-files 2>/dev/null | LC_ALL=C awk -v config="$config" -v checkout="$checkout" '
    FNR == NR { if ($0 == "mirrored=(") on = 1; else if ($0 == ")") on = 0; else if (on) mirrored[$1] = 1; next }
    { name = $0; sub(/^src\//, "", name) }
    name != "PROMPTS.md" { print name "\t" (name in mirrored ? config "/" name : checkout "/" $0) }
  ' "$sync" -
}

# Prints the command and the text of each script it names whose path, with the
# variables the command sets filled in, leads to a file. Tests are left out,
# since they work on copies, and so is sync.sh, which lists every published
# file.
words() {
  printf '%s\n' "$command"
  printf '%s\n' "$command" | LC_ALL=C awk '
    { c = c $0 "\n" }
    END {
      gsub(/["\047]/, "", c)
      home = value["HOME"] = ENVIRON["HOME"]
      n = split(c, word, /[ \t\n;&|()<>`]+/)
      for (i = 1; i <= n; i++) {
        w = word[i]
        while (match(w, /\$[{]?[A-Za-z_][A-Za-z_0-9]*[}]?/)) {
          name = substr(w, RSTART, RLENGTH)
          gsub(/[${}]/, "", name)
          w = substr(w, 1, RSTART - 1) value[name] substr(w, RSTART + RLENGTH)
        }
        name = ""
        if (match(w, /^[A-Za-z_][A-Za-z_0-9]*=/)) {
          name = substr(w, 1, RLENGTH - 1)
          w = substr(w, RLENGTH + 1)
        }
        if (w ~ /^~\//) w = home substr(w, 2)
        if (name != "") value[name] = w
        if (w ~ /\.(sh|zsh|bash|py|mjs|cjs|js|ts|rb|pl|swift)$/ && w !~ /(^|\/)(tests?\/|sync\.sh$)|\.(test|spec)\.[a-z]+$/ && !(w in seen)) {
          seen[w] = 1
          print w
        }
      }
    }' | while IFS= read -r script; do
      [ ! -f "$script" ] || cat "$script"
    done | head -c 200000
}

# Succeeds when sync.sh installed file $1 at or after epoch $2.
installed_since() {
  [ -f "$installs" ] && awk -v t="$2" -v f="$1" '$1 >= t && substr($0, index($0, " ") + 1) == f { found = 1 } END { exit 1 - found }' "$installs"
}

# Holds the lock until the hook exits, and breaks one held for 5 seconds.
seen=""
take_lock() {
  local tries=0
  until mkdir "$store/lock" 2>/dev/null; do
    tries=$((tries + 1))
    if [ "$tries" -ge 250 ]; then
      rmdir "$store/lock" 2>/dev/null
      tries=0
    fi
    sleep 0.02
  done
  trap '[ -z "$seen" ] || rm -f "$seen"; rmdir "$store/lock" 2>/dev/null' EXIT
}

# Prints "<before> <after>" of the change of path $3 from blob $1 to blob $2
# less the other sessions' edits in $seen that start where it starts or end
# where it ends, in turn. One that ends at $1 was in the snapshot already.
own_part() {
  [ -s "$seen" ] || { printf '%s %s\n' "$1" "$2"; return; }
  LC_ALL=C awk -v from="$1" -v to="$2" -v p="$3" '
    { path = $0; sub(/^[^ ]+ [^ ]+ /, "", path) }
    path == p && $2 != from { n++; a[n] = $1; b[n] = $2 }
    END {
      do { moved = 0; for (i = 1; i <= n; i++) if (!(i in used) && from != to && a[i] == from) { from = b[i]; used[i] = moved = 1 } } while (moved)
      do { moved = 0; for (i = 1; i <= n; i++) if (!(i in used) && from != to && b[i] == to) { to = a[i]; used[i] = moved = 1 } } while (moved)
      print from, to
    }' "$seen"
}

case "$event" in
  PreToolUse)
    case "$scope" in
      none) exit 0 ;;
      target) case "$target" in "$config"/* | "$checkout"/*) ;; *) exit 0 ;; esac ;;
    esac
    mkdir -p "$store/pending" 2>/dev/null || exit 0
    find "$store" -type f -mtime +14 -delete 2>/dev/null
    watched="$(published | LC_ALL=C awk -F '\t' -v scope="$scope" -v target="$target" -v checkout="$checkout" '
      function named(path) { sub(/.*\//, "", path); return index(text, path) }
      FNR == NR { text = text $0 "\n"; next }
      scope == "target" { if (target == $2 || target == checkout "/" $1 || target == checkout "/src/" $1) print $1 "\t" target; next }
      named($1) || (scope == "reflow" && $1 ~ /^((CLAUDE|README)\.md|skills\/pull-requests\/[^\/]*\.md|docs\/[^\/]*\.md)$/)
    ' <(words) - | while IFS=$'\t' read -r path file; do
      [ ! -f "$file" ] || printf '%s\t%s\n' "$path" "$file"
    done)"
    [ -n "$watched" ] || exit 0
    take_lock
    blobs="$(printf '%s\n' "$watched" | cut -f 2 | git -C "$checkout" hash-object -w --no-filters --stdin-paths 2>/dev/null)" || exit 0
    {
      date +%s
      git -C "$checkout" rev-parse HEAD 2>/dev/null || echo none
      paste <(printf '%s\n' "$blobs") <(printf '%s\n' "$watched")
    } > "$pending" 2>/dev/null
    ;;
  PostToolUse | PostToolUseFailure)
    [ -f "$pending" ] || exit 0
    take_lock
    seen="$pending.seen"
    { IFS= read -r started; IFS= read -r head; watched="$(cat)"; } < "$pending"
    rm -f "$pending"
    [ "$scope" != target ] || [ "$event" = PostToolUse ] || exit 0
    now="$(git -C "$checkout" rev-parse HEAD 2>/dev/null || echo none)"
    present="$(printf '%s\n' "$watched" | while IFS=$'\t' read -r before path file; do
      [ ! -f "$file" ] || printf '%s\t%s\t%s\n' "$before" "$path" "$file"
    done)"
    [ -n "$present" ] || exit 0
    afters="$(printf '%s\n' "$present" | cut -f 3 | git -C "$checkout" hash-object -w --no-filters --stdin-paths 2>/dev/null)" || exit 0
    others="$(find "$store/pending" -type f ! -name '*.seen' ! -name "$session.*" -mmin -1440 2>/dev/null)"
    paste <(printf '%s\n' "$afters") <(printf '%s\n' "$present") | while IFS=$'\t' read -r after before path file; do
      [ "$after" != "$before" ] || continue
      installed_since "$file" "$started" && continue
      [ "$now" != "$head" ] && [ "$(git -C "$checkout" rev-parse --verify --quiet "$now:src/$path" || git -C "$checkout" rev-parse --verify --quiet "$now:$path")" = "$after" ] && continue
      read -r from to < <(own_part "$before" "$after" "$path")
      if [ "$from" = "$to" ]; then
        [ "$scope" = target ] || continue
        from="$before" to="$after"
      fi
      printf '%s %s %s\n' "$from" "$to" "$path" >> "$store/$session"
      [ -z "$agent" ] || printf '%s %s %s\n' "$to" "$agent" "$path" >> "$store/agents/$session"
      printf '%s\n' "$others" | while IFS= read -r other; do
        [ -n "$other" ] && grep -q -F "$(printf '\t%s\t' "$path")" "$other" 2>/dev/null &&
          printf '%s %s %s\n' "$from" "$to" "$path" >> "$other.seen"
      done
    done
    ;;
esac
exit 0
