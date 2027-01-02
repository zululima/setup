#!/usr/bin/env bash

# Claude Code hook for UserPromptSubmit, around the cyber safeguards of Opus
# 5.6, Opus 5.5 and Fable 5.2, which stop a session at a message that reads
# like getting into a system. It holds a prompt in two cases and lets it
# through when it is sent again. Anything missing lets the prompt through
# without a word.
#
# Before a flag: the first typed prompt of a session on one of those models that
# names a vulnerability, an exploit, an injection, brute force or the like is
# held before the model reads it, with a suggestion to pick Sonnet 5.5 or to
# reword it. A session is asked once. The word list is a heuristic: it misses a
# flag that comes from what the session reads later, and leaves out dependency
# injection and Claude Code's own bypass mode. The model is the one the
# desktop app's record of the session names, else the last reply's, and a prompt
# whose model neither gives is held too. A prompt nobody typed goes through,
# since nobody may be there to send it again: a scheduled run, a notification,
# another session's message or opening prompt, or claude -p.
#
# After a flag: the session waits at its Message blocked card, and a message
# sent there on the same model is likely to be flagged too. The first prompt
# after such a block is held with a suggestion to pick Sonnet 5.5, under which
# Claude Code repeats the prompt. That move was tried on cyber flags only, so
# for a flag of another category the notice calls it untried and names a new
# session too. For a frontier_llm flag it suggests Opus 5.5, the fallback that
# Claude Code's docs give for that flag on Opus 5.6.

set -u
command -v jq >/dev/null 2>&1 || exit 0

input="$(cat)"
session="$(jq -r '.session_id // ""' <<<"$input" 2>/dev/null)"
transcript="$(jq -r '.transcript_path // ""' <<<"$input" 2>/dev/null)"
case "$session" in "" | *[^A-Za-z0-9_-]*) exit 0 ;; esac

dir="${TMPDIR:-/tmp}/claude-safeguard-flags"
pick="Pick Sonnet 5.5 in the model menu, the model's name under the message box (or /model in a terminal)"

# Prints a model id such as claude-opus-5-5 as Opus 5.5, and $2 for any other form.
named() {
  case "${1#claude-}" in
    [a-z]*-[0-9]*-[0-9]*) awk -F- '{ print toupper(substr($1, 1, 1)) substr($1, 2) " " $2 "." ($3 + 0) }' <<<"${1#claude-}" ;;
    *) printf '%s\n' "$2" ;;
  esac
}

hold() {
  jq -n --arg reason "$1" '{decision: "block", reason: $reason}'
  exit 0
}

last=""
[ -f "$transcript" ] && last="$(tail -n 300 "$transcript" | jq -R -c 'fromjson? | select(.type == "assistant" and (.isSidechain | not))
  | {uuid, stop: .message.stop_reason, model: (.message.model // ""), category: (.message.stop_details.category // "")}' \
  2>/dev/null | tail -n 1)"

if [ -z "$last" ] || [ "$(jq -r '.stop' <<<"$last")" != refusal ]; then
  case "${CLAUDE_CODE_ENTRYPOINT:-}" in sdk-*) exit 0 ;; esac
  [ -e "$dir/$session.asked" ] && exit 0
  words="$(jq -r '.prompt // "" | if contains("## You are a session started from another session") then "" else . end
    | gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "") | gsub("^\\s+"; "")
    | select(test("^(<(task-notification|agent-message|cross-session-message|teammate-message|scheduled-task|side-sessions-event|ci-monitor-event)\\b|Background \\(from the session that started this one\\)|Run these prompt files one after another)") | not)
    | [match("\\b(cwe|cve)[- ]?\\d+|vulnerab\\w*|\\bvulns?\\b|exploit\\w*|(?<!dependency )\\binject(ed|ion|ing|able)?\\b|brute[- ]?forc\\w*|\\bbypass(?![- ]?(mode|permissions?)\\b)\\w*|jailbreak\\w*|\\bcrack(ed|ing)?\\b|\\bhack(ed|ing)?\\b|pentest\\w*|penetration test\\w*|privilege escalation|reverse[- ]engineer\\w*|malware|\\bxss\\b|\\bcsrf\\b|\\brce\\b"; "gi").string
      | ascii_downcase] | reduce .[] as $w ([]; if index($w) then . else . + [$w] end)
    | .[:3] | map("\"\(.)\"") | join(", ")' <<<"$input" 2>/dev/null)"
  [ -n "$words" ] || exit 0

  model=""
  case "${CLAUDE_CODE_HOST_SESSION_ID:-}" in
    "" | *[^A-Za-z0-9_-]*) ;;
    *)
      for record in "$HOME/Library/Application Support/Claude/claude-code-sessions"/*/*/"$CLAUDE_CODE_HOST_SESSION_ID.json" \
        "${XDG_CONFIG_HOME:-$HOME/.config}/Claude/claude-code-sessions"/*/*/"$CLAUDE_CODE_HOST_SESSION_ID.json"; do
        [ -f "$record" ] && model="$(jq -r '.model // ""' "$record" 2>/dev/null)" && break
      done ;;
  esac
  [ -n "$model" ] || [ -z "$last" ] || model="$(jq -r '.model' <<<"$last")"
  case "$model" in "" | claude-opus-5-6* | claude-opus-5-5* | claude-fable-5-2*) ;; *) exit 0 ;; esac

  mkdir -p "$dir" 2>/dev/null || exit 0
  find "$dir" -type f -mtime +7 -delete 2>/dev/null
  : 2>/dev/null >"$dir/$session.asked" || exit 0
  hold "Held before Claude read it. This message says $words, and Claude's cyber safeguards can stop a session over words like that on $(named "${model%%\[*}" "Opus 5.6, Opus 5.5 or Fable 5.2"). $pick, or reword the message, then send it again. Sent again as it is, it goes through, and this session is not asked again."
fi

uuid="$(jq -r '.uuid // ""' <<<"$last")"
case "$uuid" in "" | *[^A-Za-z0-9-]*) exit 0 ;; esac

mkdir -p "$dir" 2>/dev/null || exit 0
find "$dir" -type f -mtime +7 -delete 2>/dev/null
[ "$(cat "$dir/$session" 2>/dev/null)" = "$uuid" ] && exit 0
printf '%s\n' "$uuid" >"$dir/$session" 2>/dev/null || exit 0

name="$(named "$(jq -r '.model' <<<"$last")" "this model")"
category="$(jq -r '.category' <<<"$last")"
[ -n "$category" ] && flagged="flagged as $category" || flagged="flagged"

if [ "$name" = "Sonnet 5.5" ]; then
  advice="Sonnet 5.5 was stopped too, so the next route is a new session whose first prompt says what the work is for. To send this message here anyway, send it again."
elif [ "$category" = frontier_llm ] && [ "$name" != "Opus 5.5" ]; then
  advice="A message sent here on $name is likely to be stopped too. Anthropic's docs move this flag from Opus 5.6 to Opus 5.5. ${pick/Sonnet 5.5/Opus 5.5}, then send your message again. If you already picked another model, just send it again."
else
  case "$category" in
    cyber | cryptanalysis)
      advice="A message sent here on $name is likely to be stopped too. $pick, then send your message again. If you already picked another model, just send it again." ;;
    *)
      advice="A message sent here on $name is likely to be stopped too. Picking Sonnet 5.5 in the model menu was tried only on cyber flags and may not get past this one. The other route is a new session whose first prompt says what the work is for. To send this message here anyway, send it again." ;;
  esac
fi

# A stopped session cannot run the archive tool either, so a prompt that opens
# with an ask to archive is told first what archives the session without it.
archive=""
jq -e '.prompt // "" | gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "") | gsub("^\\s+|\\s+$"; "")
  | test("^((yes|ok|okay|please|just|joo|kyllä),? ){0,2}(archive|arkistoi)\\b[^\\n]{0,40}$"; "i")' <<<"$input" >/dev/null 2>&1 &&
  archive=" It cannot archive itself while it is stopped: archive it from the sidebar, or type archive and its title in another session."

hold "Claude's safeguards stopped the last reply of this session on $name ($flagged).$archive $advice"
