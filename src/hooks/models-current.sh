#!/usr/bin/env bash

# Claude Code PostToolUse hook for Skill. When the models skill loads, it reads
# the model list in the system prompt the transcript last recorded, such as
# Opus 5.6: 'claude-opus-5-6', and names each version above the highest one the
# skill's files give for its family. Such a model came out after the skill's last
# edit, so a pick made from the table alone can be a model behind. An older
# Claude Code lists older versions, which say nothing about the table.

set -u

command -v jq >/dev/null 2>&1 || exit 0
transcript="$(jq -r 'select(.tool_input.skill == "models") | .transcript_path // empty' 2>/dev/null)"
folder="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/models"
[ -f "$transcript" ] && [ -f "$folder/SKILL.md" ] || exit 0

missing=""
while IFS= read -r name; do
  version="${name##* }"
  newest="$(cat "$folder"/*.md | grep -owE "${name% *} [0-9]+([.][0-9]+)?" |
    sed 's/.* //' | sort -V | tail -n 1)"
  [ "$version" != "$newest" ] || continue
  [ "$(printf '%s\n' "$newest" "$version" | sort -V | tail -n 1)" = "$version" ] || continue
  missing="${missing:+$missing, }$name"
done < <(grep -F '"type":"prompt_snapshot"' "$transcript" | tail -n 1 |
  grep -oE "[A-Z][a-z]+ [0-9.]+: 'claude-[a-z0-9-]+'" | sed 's/: .*//' | sort -u)
[ -n "$missing" ] || exit 0

context="No file of ~/.claude/skills/models mentions these models that this session's \
system prompt lists: $missing. Its table is older than they are. Before saying \
which model or effort is best, or starting or offering work on one, read the \
launch page of each on anthropic.com in this turn and answer from its scores \
beside the table's. Then bring that skill up to date in this turn without asking, \
name the models there even when no row changes, commit it as the mirror skill \
says, and say in the reply what the table lacked. A subagent or workflow agent \
changes nothing and names the gap in its report."

jq -n --arg context "$context" \
  '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $context}}'
