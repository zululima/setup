#!/usr/bin/env bash

# Claude Code hook for PreToolUse on Bash, Read and Grep. The cyber safeguards
# of Opus 5.6, Opus 5.5 and Fable 5.2 can stop a session whose context reads
# like getting into a system. A call that reads how a device or program guards
# itself, such as a private key, the keychain's secrets, a licence or DRM
# check or a firmware or disk image, is put to the user first, with the move
# to Sonnet 5.5 that the models skill gives. Once the user lets a call of one
# kind run, the session asks no more about that kind. Other models, and
# anything missing, let the call through without a word.

set -u
command -v jq >/dev/null 2>&1 || exit 0
shopt -s nocasematch

input="$(cat)"
IFS=$'\037' read -r tool session agent transcript id command file path glob pattern <<<"$(jq -r '
  [.tool_name, .session_id, .agent_id, .transcript_path, .tool_use_id, .tool_input.command,
   .tool_input.file_path, .tool_input.path, .tool_input.glob, .tool_input.pattern]
  | map(. // "" | tostring | gsub("\n"; ";") | gsub("\u001f"; " ")) | join("\u001f")' <<<"$input" 2>/dev/null)"

ext='pem|p12|pfx|p8|key|mobileprovision|provisionprofile|keystore|jks'
end='([[:space:]"'"'"'|;&)]|$)'
reader='(^|[[:space:];&|(])(cat|head|tail|less|more|xxd|hexdump|od|base64|strings)[[:space:]]+([^|;&<>()]*[[:space:]])?[^[:space:]|;&<>()]*'
keys="$reader\\.($ext)$end|$reader\\.ssh/id_[[:alnum:]_]+$end|openssl[[:space:]]+(pkcs12|rsa|ec|pkey|pkcs8)[^|;&]*[[:space:]]-in[[:space:]]|security[[:space:]]+cms[[:space:]]+-D|ssh-keygen[^|;&]*[[:space:]]-y([[:space:]]|$)|codesign[^|;&]*--extract-certificates"
keychain="security[[:space:]]+(dump-keychain|export([[:space:]]|$)|find-(generic|internet)-password[^|;&]*[[:space:]]-[[:alpha:]]*[wg]([[:space:]]|$))"
licence="licen[cs]e[ _-]?(check|verif|validat|server|bypass|crack)|serial[ _-]?(number[ _-]?)?(check|verif|validat|generat|algorithm)|(^|[^[:alnum:]-])keygen([^[:alnum:]]|$)|steamstub|steamless|denuvo|securom|anti-?tamper|unstub|(drm|licen[cs]e|activation|serial)[ _-]?(bypass|crack|patch|strip)|(crack|bypass)(ed|ing|es)?[ _-]+(the[ _-]+)?(drm|licen[cs]e|activation|serial|protection)"
images="hdiutil[[:space:]]+(attach|mount)([^|;&]*[[:space:]]-nomount|[^|;&]*\\.(img|iso|bin|ipsw)$end)|(^|[[:space:];&|(])(binwalk|unsquashfs|sasquatch|jefferson|ubireader_[a-z_]+|img4tool|losetup|kpartx|guestmount|qemu-nbd|debugfs)[[:space:]]|mount[^|;&]*-o[^|;&]*loop|\\.(ipsw|img4|im4p)([^[:alnum:]]|$)|(^|[[:space:];&|(])dd[[:space:]][^|;&]*if=[^[:space:]]*\\.(img|iso|bin|ipsw)$end"
keyfile="\\.($ext)\$|(^|/)\\.ssh/id_[[:alnum:]_]+\$"

kind=
target=
check() {
  [[ $2 =~ $3 ]] || return 1
  kind="$1"
  target="${BASH_REMATCH[0]#[[:space:];&|(]}"
  target="${target%[[:space:];&|)]}"
}
case "$tool" in
  Bash) check key "$command" "$keys" || check keychain "$command" "$keychain" ||
    check licence "$command" "$licence" || check image "$command" "$images" ;;
  Read) check key "$file" "$keyfile" || check image "$file" '\.(ipsw|img4|im4p)$' ;;
  Grep) check key "$path" "$keyfile" || check key "$glob" "\\.($ext)\$" ||
    check key "$pattern" 'PRIVATE KEY' || check licence "$pattern" "$licence" ;;
esac
[ -n "$kind" ] || exit 0

case "$session" in "" | *[^A-Za-z0-9_-]*) exit 0 ;; esac
case "$agent" in *[^A-Za-z0-9_-]*) exit 0 ;; esac
case "$id" in *[^A-Za-z0-9_-]*) exit 0 ;; esac
log="$transcript"
[ -n "$agent" ] && log="${transcript%.jsonl}/subagents/agent-$agent.jsonl"
[ -f "$log" ] || exit 0
sub=false
[ -n "$agent" ] && sub=true
model="$(tail -n 200 "$log" | jq -R -r --argjson sub "$sub" 'fromjson?
  | select(.type == "assistant" and ($sub or (.isSidechain | not)))
  | .message.model // empty | select(startswith("claude-"))' 2>/dev/null | tail -n 1)"
case "$model" in
  claude-opus-5-6*) name="Opus 5.6" ;;
  claude-opus-5-5*) name="Opus 5.5" ;;
  claude-fable-5-2*) name="Fable 5.2" ;;
  *) exit 0 ;;
esac

dir="${TMPDIR:-/tmp}/claude-safeguard-asks"
mkdir -p "$dir" 2>/dev/null || exit 0
find "$dir" -type f -mtime +7 -delete 2>/dev/null
mark="$dir/$session${agent:+-$agent}-$kind"
asked="$(cat "$mark" 2>/dev/null)"
[ "$asked" = allowed ] && exit 0
case "$asked" in
  "" | *[^A-Za-z0-9_-]*) ;;
  *)
    ran="$(grep -F "\"tool_use_id\":\"$asked\"" "$log" 2>/dev/null | jq -R -r --arg id "$asked" 'fromjson?
      | .message.content[]? | select(.type? == "tool_result" and .tool_use_id == $id)
      | .content | if type == "array" then map(.text? // "") | join(" ") else tostring end
      | startswith("The user doesn'"'"'t want to proceed") | not' 2>/dev/null | tail -n 1)"
    if [ "$ran" = true ]; then
      printf 'allowed\n' >"$mark" 2>/dev/null
      exit 0
    fi ;;
esac
printf '%s\n' "$id" >"$mark" 2>/dev/null

case "$kind" in
  key) what="a private key or certificate" ;;
  keychain) what="secrets in the keychain" ;;
  licence) what="a licence, serial-number or DRM check" ;;
  image) what="a firmware or disk image" ;;
esac
[ "${#target}" -gt 80 ] && target="${target:0:77}..."
jq -n --arg reason "This call reads $what ($target). The cyber safeguards of $name can stop a session for that. To take this step on Sonnet 5.5, deny it: this session then switches to Sonnet 5.5 at xhigh effort once its turn ends and goes on there at your next message. To take it here on $name, allow it, and this session asks no more about $what." \
  --arg context "safeguard-step-ask.sh put this call to the user: it reads $what, which the cyber safeguards of $name can stop the session for. If the user denied it, that is their yes to the move to Sonnet 5.5 that the models skill gives: call the usage mod's switch_model tool, mcp__usage__switch_model, with the model claude-sonnet-5-5, the effort xhigh and no session, then end the turn with a next-step box that asks whether to go on with the step on Sonnet 5.5, Go on first. Do not reach the same read another way." \
  '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $reason, additionalContext: $context}}'
exit 0
