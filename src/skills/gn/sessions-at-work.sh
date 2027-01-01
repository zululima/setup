#!/bin/bash
# Prints one line for each Claude Code session on this computer that is still at work, and one for
# a dream run here. No line means that every turn has ended, with nothing left to carry it on.
# Each live session's process keeps its status in ~/.claude/sessions/<pid>.json. At work is a
# session
#   - whose turn runs, unless no message has reached its transcript or an agent's for 15 minutes,
#     as when an approval prompt or a usage limit holds it
#   - whose turn has ended while a background job runs or waits, which the usage mod marks with a
#     gear in a desktop session's title, and which shows in a terminal one by the shell of a
#     background command, or by its agents' transcripts still growing
# A dream run counts by its own marker, also while it waits for its 5-hour limit to reset. A file
# that cannot be read counts as work, so nothing that waits for the sessions goes ahead on it.

set -u
dir=${CLAUDE_SESSIONS_DIR:-$HOME/.claude/sessions}
projects=${CLAUDE_PROJECTS_DIR:-$HOME/.claude/projects}
marker=${DREAM_MARKER:-$HOME/.claude/dream/running.json}
stall=900
marker_life=1800
now=$(date +%s)

[ -d "$dir" ] || { echo "no $dir"; exit 1; }

# The title without the marks in front of it.
bare() { LC_ALL=C sed -E 's/^(([^ -~]+|[0-9]+[mh]|<1[mh]) )+//' <<<"$1"; }

agents_grow() {
  [ -n "$(find "$projects"/*/"$1" -name 'agent-*.jsonl' -newermt "@$(( now - stall ))" \
    -print -quit 2>/dev/null)" ]
}

# Claude Code runs each command in a shell below the session's process that loads a file of
# shell-snapshots. One that waits for the other sessions is no work, or two such waits never end.
shell_runs() {
  local level=$1 pid line
  while level=$(pgrep -d, -P "$level"); do
    for pid in ${level//,/ }; do
      line=$(tr '\0' ' ' 2>/dev/null <"/proc/$pid/cmdline") || continue
      [[ $line != *sessions-idle-wait.sh* ]] || continue
      [[ $line != *" -c "*/shell-snapshots/snapshot-* ]] || return 0
    done
  done
  return 1
}

# The transcript's own time is no sign of work, since each change of the title is written there.
talks() {
  local file last
  for file in "$projects"/*/"$1.jsonl"; do
    [ -e "$file" ] || continue
    last=$(tail -c 400000 "$file" | jq -rR 'fromjson? | select(.type == "user" or
      .type == "assistant") | .timestamp // empty' | tail -1)
    if [ -n "$last" ]; then last=$(date -d "$last" +%s); else last=$(stat -c %Y "$file"); fi
    [ $(( now - last )) -ge $stall ] || return 0
  done
  return 1
}

for f in "$dir"/*.json; do
  [ -e "$f" ] || continue
  if ! row=$(jq -er '[.pid, .procStart, .sessionId, .status // "", .entrypoint // "",
      .pidDomain // "linux:", ((.statusUpdatedAt // 0) / 1000 | floor), .name // ""]
      | map(tostring) | join("\u001f")' "$f" 2>/dev/null); then
    [ ! -e "$f" ] || echo "a session whose file ${f##*/} cannot be read"
    continue
  fi
  IFS=$'\x1f' read -r pid start id status entry domain since name <<<"$row"
  case $entry in claude-desktop | cli) ;; *) continue ;; esac
  case $domain in linux:*) ;; *) continue ;; esac
  [ "$(awk '{print $22}' "/proc/$pid/stat" 2>/dev/null)" = "$start" ] || continue
  title=$(bare "$name")
  if [[ $name =~ ^([^ ]+\ )*⚙ ]] || { [ "$entry" = cli ] && shell_runs "$pid"; }; then
    echo "${title:-$id} (background work)"
  elif [ "$status" = idle ]; then
    ! agents_grow "$id" || echo "${title:-$id} (agents)"
  elif [ $(( now - since )) -lt $stall ] || talks "$id" || agents_grow "$id"; then
    echo "${title:-$id}"
  fi
done

if [ -e "$marker" ]; then
  jq -r --arg host "$(uname -n)" --argjson now "$now" --argjson life $marker_life '
    select(.machine == $host)
    | select($now - (.aliveEpoch // 0) < $life or $now - (.waitUntil // 0) < $life)
    | "a dream run"' "$marker" 2>/dev/null || echo "a dream run whose marker cannot be read"
fi
exit 0
