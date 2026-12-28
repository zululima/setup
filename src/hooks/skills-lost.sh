#!/usr/bin/env bash

# Claude Code hook for SessionStart after a compaction. The compaction gives
# back each skill the session loaded cut to its first 20,000 characters and as
# it stood when it loaded, however often its file has changed since, and
# leaves out whole a skill loaded since the compaction before when the
# session's process started again in between, since a resume restores only the
# skills that compaction gave back. Some builds then write a second
# invoked_skills attachment whose skillsToReload names the skills Claude Code
# tells the session to load again, and a call of the Skill tool gives those
# back in the old text too, after a line that opens with "(Reload of". This
# names each skill of ~/.claude/skills or the project's .claude/skills whose
# file no longer matches the copy given back. Of the rest, those in
# skillsToReload are left to Claude Code, and this names each other skill left
# out, and for each over that size the sections past the cut and the line to
# read them from, worked out from the file each time. Nothing lost or changed,
# or jq missing, adds nothing.

set -u
command -v jq >/dev/null 2>&1 || exit 0

source="" transcript="" cwd=""
{
  IFS= read -r source
  IFS= read -r transcript
  IFS= read -r cwd
} < <(jq -r '.source // "", .transcript_path // "", .cwd // ""' 2>/dev/null)
[ "$source" = compact ] && [ -f "$transcript" ] || exit 0

pid=$PPID
for _ in 1 2 3 4 5; do
  name="$(ps -o comm= -p "$pid" 2>/dev/null)"
  case "${name##*/}" in
    sh | bash | zsh | dash | -sh | -bash | -zsh) pid="$(ps -o ppid= -p "$pid" | tr -d ' ')" ;;
    *) break ;;
  esac
done
elapsed="$(ps -o etime= -p "$pid" 2>/dev/null | awk '{
  t = $1; d = 0
  if (i = index(t, "-")) { d = substr(t, 1, i - 1); t = substr(t, i + 1) }
  n = split(t, a, ":"); s = 0
  for (k = 1; k <= n; k++) s = s * 60 + a[k]
  print d * 86400 + s }')"
case "$elapsed" in "" | *[^0-9]*) started=0 ;; *) started=$(($(date +%s) - elapsed)) ;; esac

skills="$("$(dirname "$0")/transcript-lines.sh" "$transcript" '"name":"Skill"' '"invoked_skills"' |
  jq -rs --argjson started "$started" '
  [.[] | select(.type == "attachment" and .attachment.type == "invoked_skills")] as $all
  | ($all | last | .timestamp) as $at
  | [$all[] | select(.timestamp == $at) | .attachment] as $latest
  | [$latest[].skillsToReload[]? | select(type == "string")] as $told
  | ([$latest[].skills[]?.name] + $told) as $back
  | [.[] | select(.type == "assistant")
     | ((.timestamp // "") | sub("\\.[0-9]+Z$"; "Z") | (try fromdateiso8601 catch 0)) as $t
     | .message.content[]? | select(.type == "tool_use" and .name == "Skill")
     | {name: .input.skill, t: $t} | select(.name | type == "string")] as $loaded
  | [$latest[] | (.skills[]?, .reloadTexts[]?) | objects] as $copies
  | ($back + [$loaded[].name]) | unique[] | . as $n
  | (if ($told | index($n)) then "told"
     elif ($back | index($n)) or any($loaded[]; .name == $n and .t >= $started)
     then "back" else "out" end)
    + "\t\($n)\t\([$copies[] | select(.name == $n) | .content | strings] | last // "" | @json)"
  ' 2>/dev/null)"
[ -n "$skills" ] || exit 0

# Succeeds when skill file $1 no longer matches $2, the copy given back as a JSON
# string. A copy ends with the arguments of its call, or at the cut.
changed() {
  local copy text
  copy="$(printf '%s' "$2" | jq -r .)"
  [[ $copy == "Base directory for this skill: "* ]] || return 1
  copy="${copy#*$'\n\n'}"
  text="$(awk 'NR == 1 && $0 == "---" { front = 1; next }
    front { if ($0 == "---") front = 0; next }
    body || $0 != "" { body = 1; print }' "$1")"
  [[ $copy != "$text"* ]] || return 1
  [ "${#copy}" -lt 19000 ] || [[ $text != "${copy:0:19000}"* ]]
}

notes="" old=""
while IFS=$'\t' read -r state name copy; do
  if [ "$state" = out ]; then
    notes="$notes- $name was left out whole, since it loaded before this session last"
    notes="$notes restarted. Before a step it covers, load it again with the Skill tool,"
    notes="$notes as a reload and not a new run."$'\n'
    continue
  fi
  case "$name" in */* | *:*) continue ;; esac
  file="$HOME/.claude/skills/$name/SKILL.md"
  [ -f "$file" ] || file="$cwd/.claude/skills/$name/SKILL.md"
  [ -f "$file" ] || continue
  case "$file" in "$HOME"/*) shown="~${file#"$HOME"}" ;; *) shown="$file" ;; esac
  if changed "$file" "$copy"; then old="$old${old:+, }$shown"; continue; fi
  [ "$state" = back ] || continue
  note="$(awk -v header="Base directory for this skill: ${file%/SKILL.md}" \
    -v shown="$shown" -v skill="$name" '
    BEGIN { used = length(header) + 2; limit = 20000 - 100 }
    NR == 1 && $0 == "---" { front = 1; next }
    front { if ($0 == "---") front = 0; next }
    !body && $0 == "" { next }
    { body = 1 }
    /^## / { heading = "\"" substr($0, 4) "\""; start = NR; if (cut) lost[++n] = heading }
    !cut && (used += length($0) + 1) > limit {
      cut = NR; from = start ? start : NR
      if (/^## /) lost[++n] = heading; else partial = heading
    }
    END {
      if (!cut) exit
      for (i = 1; i <= n; i++) list = list (i == 1 ? "" : i == n ? " and " : ", ") lost[i]
      what = n ? "the section" (n > 1 ? "s " : " ") list : ""
      if (partial != "") what = "the end of " partial (n ? " and " what : "")
      if (what == "") what = "lines " cut " to " NR
      printf "- %s came back cut at line %d of %d of %s, so this session lacks %s.",
        skill, cut, NR, shown, what
      printf " Before a step that text covers, Read the file from line %d.\n", from
    }' "$file")"
  [ -n "$note" ] && notes="$notes$note"$'\n'
done < <(printf "%s\n" "$skills")
[ -n "$notes$old" ] || exit 0
[ -z "$old" ] || notes="$notes- The files of these have changed since the text given back was loaded: $old.\
 Before a step one of them covers, load that skill again with the Skill tool, and if the answer opens\
 with \"(Reload of\", which is the old text once more, Read the file instead."$'\n'

jq -n --arg c "This compaction gave back these skills cut, out of date or not at all:"$'\n'"$notes" \
  '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $c}}'
