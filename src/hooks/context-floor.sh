#!/usr/bin/env bash

# Claude Code hook for SessionStart after a compaction. In a session that has
# run for long, the first call after a compaction can already hold most of what
# starts the next one, so it compacts every few calls, and each compaction
# writes the whole context to the cache again. This compares, for every
# compaction of the last hour with a call after it, the tokens of that first
# call with the tokens the compaction started from. Once two of them left under
# 60,000 tokens, the one that just ran makes three, and the session is told to
# offer a new one, as limits.md of the models skill says. The transcript, whose
# format Claude Code does not document, is read from its end, since a long one
# takes seconds to read whole. A Harness chat, marked with HARNESS_CHAT, and a
# session of the prompt spawner, marked with CLAUDE_PROMPT_BATCH, have no box
# for the offer.

set -u
[ -z "${HARNESS_CHAT:-}" ] || exit 0
[ -z "${CLAUDE_PROMPT_BATCH:-}" ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

source="" transcript=""
{
  IFS= read -r source
  IFS= read -r transcript
} < <(jq -r '.source // "", .transcript_path // ""' 2>/dev/null)
[ "$source" = compact ] && [ -f "$transcript" ] || exit 0

if command -v tac >/dev/null 2>&1; then backwards=(tac); else backwards=(tail -r); fi

# Read backwards, the last call seen before a compaction's record is the first
# one after it. A record with no call after it is the compaction that just ran.
floor="$("${backwards[@]}" "$transcript" 2>/dev/null |
  LC_ALL=C grep -E '"subtype":"compact_boundary"|"type":"assistant"' |
  jq -rR --unbuffered 'fromjson? // empty
    | (.timestamp // "" | sub("\\.[0-9]+Z$"; "Z") | try fromdateiso8601 catch empty) as $at
    | if .type == "system" and .subtype == "compact_boundary"
      then "compaction \($at) \(.compactMetadata.preTokens | numbers)"
      elif .type == "assistant" and .isSidechain != true
      then "call \($at) \([.message.usage // {} | .input_tokens, .cache_creation_input_tokens,
        .cache_read_input_tokens | numbers] | add | select(. != null and . > 0))"
      else empty end' 2>/dev/null |
  awk -v now="$(date +%s)" '
    now - $2 > 3600 { exit }
    $1 == "call" { first = $3; next }
    !first { next }
    { if (!last) last = first
      if ($3 - first < 60000 && ++n == 2) { print last; exit }
      first = 0 }')"
[ -n "$floor" ] || exit 0

jq -n --arg c "This session has compacted at least three times within an hour, and two of those \
compactions left it under 60,000 tokens of room. After the last one before this it started again \
at $floor tokens. Finish the part in hand here. If work is left when no background run is in \
flight, the closing reply offers to go on in a new session, unless the user said no to that offer \
today: read limits.md of the models skill and follow its bullet on context-floor.sh." \
  '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $c}}'
