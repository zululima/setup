#!/usr/bin/env bash

# Reads what the usage mod shows from the transcripts: when a prompt cache goes
# cold and when a sign-in ends. The other modes total tokens, what they would
# cost at the first-party API list prices and their energy.
# The transcript repeats a response's usage on every streamed block, so each
# response id counts once. A model missing from the price table adds tokens but
# no cost, and the totals say how many responses it gave.
#
#   usage.sh --status <session id or transcript>
#                           the second the cache goes cold and the second a
#                           sign-in in its Chrome tabs ends or 0, a line each,
#                           for the mod to count down from
#   usage.sh --next <session id>
#                           a row per open desktop session of the last hour
#                           with a title, for the mod to put a fire and its
#                           minutes, an alarm clock, an ice cube or a gear
#                           before it: the second its cache goes
#                           cold (0 for this one), the title, own or title, its
#                           record, where the title came from and its session
#                           id, tab-separated
#   usage.sh --titles <session id>
#                           those rows for the open desktop sessions quiet for
#                           over an hour, whose cache is cold for certain
#   usage.sh --index [<minutes>]
#                           a row per desktop session, archived ones too, or
#                           only those changed within the minutes, for the mod
#                           to refuse a title Cmd+K would list another session
#                           for: its record, its pull request number, its
#                           title, then its earlier titles
#                           These four leave with 75, and print nothing, while
#                           another of them still runs on this machine after
#                           a wait of three seconds, or when a long transcript
#                           takes more than one run, which the next one goes on
#                           with. The lists of --next, --titles and --index stay
#                           in usage-next/shared, under the second the run
#                           started, for every session's mod and next run
#   usage.sh --run <folder> the tokens, cost and energy of every transcript
#                           under the folder, such as a workflow run's, by kind
#                           and model

set -u
command -v jq >/dev/null 2>&1 || exit 0

# Dollars per million tokens: input, output, cache read, cache write for the
# 5-minute and the 1-hour cache. Writes cost 1.25 and 2 times input.
common='
  def prices: {
    "claude-fable-5-2":  [8, 40, 0.2, 10, 16],
    "claude-mythos-5-2": [8, 40, 0.2, 10, 16],
    "claude-fable-5-1":  [10, 50, 0.25, 12.5, 20],
    "claude-mythos-5-1": [10, 50, 0.25, 12.5, 20],
    "claude-fable-5":    [10, 50, 1, 12.5, 20],
    "claude-opus-5-6":   [4, 20, 0.2, 5, 8],
    "claude-opus-5-5":   [4, 20, 0.2, 5, 8],
    "claude-opus-5":     [5, 25, 0.5, 6.25, 10],
    "claude-opus-4-8":   [5, 25, 0.5, 6.25, 10],
    "claude-sonnet-5-6": [2, 10, 0.1, 2.5, 4],
    "claude-sonnet-5-5": [2, 10, 0.1, 2.5, 4],
    "claude-sonnet-5":   [2, 10, 0.2, 2.5, 4],
    "claude-haiku-5-5":  [0.1, 0.5, 0.01, 0.125, 0.2],
    "claude-haiku-4-5":  [1, 5, 0.1, 1.25, 2]
  };
  def n: . // 0;
  def secs: (.[0:19] + "Z" | fromdateiso8601) + ((.[20:23] | tonumber?) // 0) / 1000;
  def scan: reduce (inputs | fromjson? | select(.timestamp != null)) as $e ({seen: {}, r: []};
      (if $e.uuid != null then .seen[$e.uuid] = ($e.timestamp | secs) else . end)
      | if $e.type == "assistant" and $e.message.usage != null
          and $e.message.model != "<synthetic>" and $e.message.id != null
        then .r += [{id: $e.message.id, model: $e.message.model, u: $e.message.usage,
          at: ($e.timestamp | secs), parent: $e.parentUuid}]
        else . end);

  # A request goes out once the entry it answers is written, and the cache
  # stays warm from then. The response is stamped when its first block is
  # done, seconds later, minutes after a long thought.
  def grouped: .seen as $seen
    | .r | group_by(.id)
    | map(min_by(.at) as $first
      | ($seen[$first.parent // empty] // $first.at) as $sent
      | {id: .[0].id, model: .[0].model, u: .[-1].u, at: $first.at,
         busy: ([(map(.at) | max) - $sent, 0] | max)});
  def responses: scan | grouped;

  # Energy: the seconds from the entry a response answers to its last block,
  # times the share of one request in an 8-GPU H100 node as "How Hungry is AI?"
  # (arXiv 2505.09598) models a flagship model: 8 requests to a batch, the GPUs
  # (8 x 700 W) at 45-60% of their draw, the rest of the 10.2 kW node at half,
  # and a PUE of 1.14 (AWS), about 0.75 kW. Grams of CO2e per kWh: the Ember
  # 2025 grid average (Our World in Data), the US for inference_geo "us", else
  # the world, since "global" may run anywhere.
  def kw: (5.6 * 0.525 + 4.6 * 0.5) / 8 * 1.14;
  def norm: .u as $u | {id, at, model, busy, geo: ($u.inference_geo // null), input: ($u.input_tokens | n),
    w5m: (if $u.cache_creation == null then ($u.cache_creation_input_tokens | n)
          else ($u.cache_creation.ephemeral_5m_input_tokens | n) end),
    w1h: ($u.cache_creation.ephemeral_1h_input_tokens | n), read: ($u.cache_read_input_tokens | n),
    output: ($u.output_tokens | n)};
  def rtokens: .input + .w5m + .w1h + .read + .output;
  def rcost: prices[.model] as $p | if $p == null then 0
    else (.input * $p[0] + .output * $p[1] + .read * $p[2] + .w5m * $p[3] + .w1h * $p[4]) / 1000000 end;
  def rkwh: .busy * kw / 3600;
  def rgrams: rkwh * (if .geo == "us" then 384.4 else 458.3 end);
  def summary: "\(map(rtokens) | add // 0) \(map(rcost) | add // 0) \(map(select(prices[.model] == null)) | length) \(map(rkwh) | add // 0) \(map(rgrams) | add // 0) \(map(.input) | add // 0) \(map(.w5m + .w1h) | add // 0) \(map(.read) | add // 0) \(map(.output) | add // 0) \(length) \(map(.at) | min // 0) \(map(.at) | max // 0)",
    (group_by(.model)[] | "\(.[0].model) \(map(rtokens) | add) \(map(rcost) | add) \(map(rkwh) | add) \(map(rgrams) | add)");'

human() {
  awk -v n="$1" 'BEGIN {
    if (n >= 1000000) { s = sprintf("%.1f", n / 1000000); sub(/\.0$/, "", s); printf "%sM", s }
    else if (n >= 1000) printf "%dk", n / 1000
    else printf "%d", n }'
}

energy() {
  awk -v k="$1" -v g="$2" 'BEGIN { printf(k < 0.1 ? "~%.3f kWh, ~%d g CO2e" : "~%.2f kWh, ~%d g CO2e", k, g + 0.5) }'
}

# Reads summary lines on stdin and prints the total, its split, the share of
# prompt tokens the warm cache served, and the same per model.
summarise() {
  read -r tokens cost unpriced kwh grams input write read output count first last || return 1
  note=""
  [ "$unpriced" -gt 0 ] && note=" ($unpriced responses from models without a price)"
  printf '%s tokens in %s responses, $%.2f at API list prices%s, %s\n' "$(human "$tokens")" "$count" "$cost" "$note" "$(energy "$kwh" "$grams")"
  printf '  input %s, cache write %s, cache read %s, output %s\n' "$(human "$input")" "$(human "$write")" "$(human "$read")" "$(human "$output")"
  awk -v r="$read" -v p="$((input + write + read))" -v t="$tokens" 'BEGIN { if (p > 0) printf "  warm cache: %.1f%% of prompt tokens, %.1f%% of all tokens\n", r * 100 / p, r * 100 / t }'
  while read -r model mtokens mcost mkwh mgrams; do
    printf '  %s: %s tokens, $%.2f, %s\n' "$model" "$(human "$mtokens")" "$mcost" "$(energy "$mkwh" "$mgrams")"
  done
}

transcripts() {
  find "$@" -name '*.jsonl' -type f 2>/dev/null
}

when() {
  date -r "$1" "$2" 2>/dev/null || date -d "@$1" "$2" 2>/dev/null
}

# The browser Claude in Chrome drives: Google Chrome on macOS, chrome or
# chromium on Linux, whose pgrep has no -q.
browsing() {
  pgrep -x 'Google Chrome|chrome|chromium' >/dev/null 2>&1
}

if [ "${1:-}" = --run ]; then
  [ -d "${2:-}" ] || { echo "usage.sh --run <folder>" >&2; exit 2; }
  files=()
  while IFS= read -r f; do files+=("$f"); done < <(transcripts "$2")
  [ "${#files[@]}" -gt 0 ] || { echo "no transcripts under $2" >&2; exit 1; }
  jq -nrR "$common"'responses | map(norm) | summary' "${files[@]}" 2>/dev/null | summarise
  exit 0
fi

# One record per response, for the usage log: usage.sh --log <after> <file>...
# prints the responses of the files that began after <after>, in seconds.
if [ "${1:-}" = --log ]; then
  after=${2:-0}
  shift 2 || exit 2
  [ "$#" -gt 0 ] || exit 0
  jq -ncR --argjson after "$after" "$common"'responses | map(select(.at > $after) | norm)[]' "$@" 2>/dev/null
  exit 0
fi

# Totals of the usage log for a period: usage.sh --since <ISO time> [<ISO time until>]
if [ "${1:-}" = --since ]; then
  [ -n "${2:-}" ] || { echo "usage.sh --since <ISO time> [<until>]" >&2; exit 2; }
  log="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/usage-log"
  ls "$log"/*.jsonl >/dev/null 2>&1 || { echo "no usage log in $log" >&2; exit 1; }
  jq -nrR --arg since "$2" --arg until "${3:-9999}" "$common"'
    def at_of($t): ($t | secs);
    (at_of($since)) as $from | (if $until == "9999" then 1e12 else at_of($until) end) as $to
    | reduce (inputs | fromjson? | select(.id != null)) as $r ({}; .[$r.id] = $r)
    | [.[] | select(.at >= $from and .at < $to)] | summary' "$log"/*.jsonl 2>/dev/null | {
    IFS= read -r head || exit 1
    set -- $head
    printf 'From %s to %s:\n' "$(when "${11%.*}" '+%a %d.%m. %H:%M')" "$(when "${12%.*}" '+%a %d.%m. %H:%M')"
    echo "Counts only the responses logged on this machine."
    { echo "$head"; cat; } | summarise
  }
  exit 0
fi

# Minutes a sign-in lasts unused, from the service's own page or code where it
# gives them: S-Pankki 15, OmaKanta 30, and Nordea, Danske Bank and POP Pankki
# 5. The others publish none, so they get those 5.
# A host counts with its subdomains, and each key is the host a service's own
# sign-in link leads to, where its signed-in pages live, so a visit to its public
# pages, on www.kela.fi or www.nordea.fi say, starts no sign-in. Left out until
# a source settles where their signed-in pages are: OP and the suomi.fi portal
# (30), which share a host with their public pages, OmaSP, Handelsbanken and
# OmaVero (60). Each Claude in Chrome result lists the tabs of the session's
# group, so the last one tells which are open, and a tab's sign-in runs from the
# last acting call made on that tab. Clicks made by hand in it leave no trace
# here, so such a sign-in can only last longer than counted.
#
# A host in lasting ends a sign-in a fixed time after it, used or not, which it
# keeps in a cookie its own expiry warning reads: Työmarkkinatori's session_exp
# moved on neither a reload nor an API call, only on that warning's button. The
# sign-in is made by hand on the via pages, so its minutes run from the first
# result that shows the tab back on the host, and hold in every tab on it, as
# the cookie does. It ends sooner than counted by as long as Claude took to look
# again after it, and later only after a click on that button.
signins='
  def minutes: {
    "netbank.nordea.fi": 5, "online.s-pankki.fi": 15, "ebank.danskebank.fi": 5,
    "verkkopankki.aktia.fi": 5, "verkkopankki.saastopankki.fi": 5,
    "verkkopankki.poppankki.fi": 5, "online.alandsbanken.fi": 5,
    "oma.kela.fi": 5, "kansalainen.kanta.fi": 30
  };
  def lasting: {
    "tyomarkkinatori.fi": {minutes: 60, via: "^(tunnistautuminen\\.suomi\\.fi|tyomarkkinatori\\.fi/kirjaudu)"}
  };
  def on($key): . == $key or endswith("." + $key);
  def signed_in: .went as $went | lasting | with_entries(.key as $key | .value.via as $via
    | .value = ([$went[] | reduce .[] as $w ({};
        if $w.to | test($via) then {via: true}
        elif .via and ($w.to | split("/")[0] | ascii_downcase | on($key)) then {at: $w.at}
        else . end) | .at // empty] | max));
  def signed_in_until: .acted as $acted | signed_in as $since
    | [.tabs.text // "" | split("\n")[] | capture("tabId (?<id>[0-9]+): .*\\(\"https?://(?<host>[^/\"?#:]+)")
        | .id as $id | (.host | ascii_downcase) as $host
        | ([lasting | to_entries[] | .key as $key | select($host | on($key)) | ($since[$key] // empty) + .value.minutes * 60] | min)
          // ([minutes | to_entries[] | .key as $key | select($host | on($key)) | .value] | min
            | select(. != null) | ($acted[$id] // empty) + . * 60)]
    | if length > 0 then min | floor else 0 end;'

# Goes over what a transcript gained and adds it to what the entries before it
# left. A response streams in blocks a few entries apart and answers an entry
# just before it, so only the last of each are kept to match them.
follow='
  # A Claude in Chrome call that a site can tell from a visit: reading the page
  # or a screenshot of it sends the site nothing.
  # A batch action can lack its name, and jq 1.8 stops at a null in ltrimstr.
  def acting($name; $input): ($name // "" | ltrimstr("mcp__claude-in-chrome__")) as $n
    | if $n == "computer" then $input.action | IN("screenshot", "zoom", "wait") | not
      elif $n == "browser_batch" then any($input.actions[]?; acting(.name; .input))
      else $n | IN("navigate", "form_input", "javascript_tool", "file_upload", "upload_image") end;
  def fresh: {seen: {}, order: [], ids: [], hour: false, sent: 0, own: 0, prompt: 0, acts: {}, acted: {}, went: {}};
  def follow: reduce (inputs | fromjson? | [., (.timestamp | secs)?] | select(length == 2)) as [$e, $at] (.;
      ($e.type | IN("user", "assistant", "attachment")) as $isTalk
      | (if $e.uuid != null then .seen[$e.uuid] = [$at, $isTalk] | .order += [$e.uuid] else . end)
      | (if $isTalk and $e.cwd != null then .cwd = $e.cwd else . end)
      | (if $e.type == "assistant" then reduce ($e.message.content[]? | select(.type? == "tool_use"
          and (.name | startswith("mcp__claude-in-chrome__")) and acting(.name; .input))) as $u (.; .acts[$u.id] = true)
         else . end)
      | if $e.type == "assistant" and $e.message.usage != null
          and $e.message.model != "<synthetic>" and $e.message.id != null
        then (if ($e.message.usage.cache_creation.ephemeral_1h_input_tokens | n) > 0 then .hour = true else . end)
          | if .ids | index($e.message.id) then .
            else .seen[$e.parentUuid // ""] as $parent
              | .ids = (.ids + [$e.message.id])[-50:]
              | .own = ([.own, $parent[0] // $at] | max)
              # The rows of the other sessions take only a turn entry for the
              # one a response answers.
              | .sent = ([.sent, if $parent[1] then $parent[0] else $at end] | max) end
        elif $e.type == "user" and $e.isMeta != true and $e.isCompactSummary != true
          and ($e.origin.kind // "human") == "human"
          and ($e.message.content | type == "string" or (type == "array" and any(.[]; .type == "text")))
        then .prompt = ([.prompt, $at] | max)
        elif $e.type == "user" and ($e.message.content | type == "array" and .[0].type == "tool_result")
        then $e.message.content[0] as $result
          | ($result.content | if type == "array" then map(.text? // "") | join("") else tostring end
             | split("Tab Context:")) as $parts
          | if ($parts | length) < 2 then .
            else .tabs = {at: $at, text: $parts[-1]}
              | reduce ($parts[-1] | capture("tabId (?<id>[0-9]+): .*\\(\"https?://(?<to>[^\"?#]*)"; "g")) as $t (.;
                  if .went[$t.id][-1].to == $t.to then . else .went[$t.id] += [{at: $at, to: $t.to}] end)
              | ($parts[-1] | capture("Executed on tabId: (?<id>[0-9]+)").id // null) as $tab
              | if $tab != null and .acts[$result.tool_use_id // ""] then .acted[$tab] = $at else . end end
        else . end)
    | .order |= .[-200:]
    | .seen = (.seen as $seen | reduce .order[] as $u ({}; .[$u] = $seen[$u]));

  def lasts: if .hour then 3600 else 300 end;
  # A prompt warms the cache as it goes out, before its first response is
  # written, for the hour a main thread writes.
  def cold: if .ids != [] then ([.sent, .prompt] | max) + lasts | floor
    elif .prompt > 0 then .prompt + 3600 | floor else 0 end;
  def own: if .ids != [] then .own + lasts | floor else 0 end;'

sessions="$HOME/Library/Application Support/Claude/claude-code-sessions"
[ -d "$sessions" ] || sessions="${XDG_CONFIG_HOME:-$HOME/.config}/Claude/claude-code-sessions"
memos="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/usage-next"

# The mod of every open session asks for these on a timer, so one of them runs
# on this machine at a time. Another waits for it, and leaves after three
# seconds to be asked for again. Every process of a run holds the lock through
# descriptor 9, so it opens when the last one ends, also one that outlived a
# killed run. A run that hangs loses the lock after five minutes: the file goes,
# and the next run locks a new one. A run that just took it has written the file
# a second later.
case "${1:-}" in
  --status | --next | --titles | --index)
    [ -d "$memos/shared" ] || mkdir -p "$memos/shared"
    exec 9>> "$memos/lock"
    asked=$(date +%s)
    # lockf spends 0.4 seconds of processor time on such a wait, asking again and
    # again, so perl waits in its place.
    if command -v flock >/dev/null; then
      flock -w 3 -E 75 9
    else
      lockf -s -t 0 9 || [ "$?" -ne 75 ] ||
        perl -e '$SIG{ALRM} = sub { exit 75 }; alarm 3; open F, ">>&=9"; flock F, 2 or exit 75' || (exit 75)
    fi
    if [ "$?" -eq 75 ]; then
      [ -z "$(find "$memos/lock" -mmin +5 2>/dev/null)" ] || { sleep 1; find "$memos/lock" -mmin +5 -delete 2>/dev/null; }
      exit 75
    fi
    echo "$$" > "$memos/lock"
    started=$(date +%s)
    part="$memos/part.$$"
    trap '[ ! -f "$part" ] || rm -f "$part"' EXIT
    ;;
esac

# Keeps the rows in part for every session, under the second the run started.
# jq stops at a record caught half-written, and the short list it then leaves,
# told by the status, is for the session that asked alone.
share() {
  [ "$2" -eq 0 ] || return 0
  { echo "$started"; cat "$part"; } > "$memos/shared/$1.$$" && mv "$memos/shared/$1.$$" "$memos/shared/$1"
}

# Those rows as one session sees them: its own says so and gives no second, and
# only it gets a row whose folder this machine lacks.
rows_for() {
  awk -F'\t' -v OFS='\t' -v id="$1" '$6 == id { $1 = 0; $3 = "own" } $3 != "elsewhere"' "$part"
}

# A list made while this run waited for the lock serves it too, so those that
# wait together read once.
case "${1:-}" in
  --next | --titles) list=${1#--} ;;
  --index) list=index-${2:-all} ;;
  *) list='' ;;
esac
if [ -n "$list" ] && read -r made 2>/dev/null < "$memos/shared/$list" && [ "$made" -gt "$asked" ] && [ "$made" -le "$started" ]; then
  tail -n +2 "$memos/shared/$list" > "$part"
  if [ "$1" = --index ]; then cat "$part"; else rows_for "${2:-}"; fi
  exit 0
fi

# Sets cold, own, ends and cwd for a transcript of a size and a change time,
# from its memo and what it gained since: the second its cache goes cold for the
# other sessions and for its own, the second a sign-in ends and the folder.
# The memo holds the size and time and those four, then how far it was read, by
# which version of this script, and the file, then what jq goes on from. It is
# written after each part, so a run that is killed or out of time loses little,
# and then the status is 1.
follow_file() {
  local f=$1 size=$2 mtime=$3 memo=$memos/${1##*/} chunk=8000000
  local was_size='' was_mtime='' at='' from='' state='' lead first got cut line
  memo=${memo%.jsonl}
  cold=0 own=0 ends=0 cwd=/
  { read -r was_size was_mtime cold own ends cwd; read -r at from; read -r state; } 2>/dev/null < "$memo"
  version=${version:-$(cksum < "$0")}
  if [ "$from" != "$version $f" ] || [ "$at" -gt "$size" ]; then
    was_size=0 was_mtime=0 at=0 state='' cold=0 own=0 ends=0 cwd=/
  elif [ "$was_size $was_mtime" = "$size $mtime" ]; then
    return 0
  elif [ "$was_size $at" = "$size $size" ]; then
    # Written anew at the same length.
    was_size=0 was_mtime=0 at=0 state=''
  fi
  while [ "$at" -lt "$size" ]; do
    # Starts at the line break it read last. Another character there means the
    # file was written anew.
    lead=$((at > 0))
    tail -c "+$((at + 1 - lead))" "$f" 2>/dev/null | head -c "$chunk" > "$part"
    if [ "$lead" = 1 ]; then
      IFS= read -r first < "$part"
      [ -z "$first" ] || { was_size=0 was_mtime=0 at=0 state=''; continue; }
    fi
    got=$(($(wc -c < "$part"))) cut=0
    [ -z "$(tail -c 1 "$part")" ] || cut=$(($(tail -n 1 "$part" | wc -c)))
    if [ "$((got - lead - cut))" -le 0 ]; then
      # The last line is still being written, or is longer than a part.
      [ "$got" -eq "$chunk" ] || return 0
      chunk=$((chunk * 2))
      continue
    fi
    { read -r line; read -r state; } < <({
      printf '%s\n' "$state"
      head -c "$((got - cut))" "$part" | LC_ALL=C grep -E '"type":"(assistant|user|attachment|system)"'
    } | jq -nrR "$common$follow$signins"'(input | fromjson? // fresh) | follow
      | "\(cold) \(own) \(signed_in_until) \(.cwd // "/")", tojson' 2>/dev/null)
    [ -n "$state" ] || return 0
    read -r cold own ends cwd <<< "$line"
    at=$((at + got - lead - cut))
    [ "$got" -lt "$chunk" ] && was_size=$size was_mtime=$mtime
    printf '%s %s %s\n%s %s %s\n%s\n' "$was_size" "$was_mtime" "$line" "$at" "$version" "$f" "$state" > "$memo.$$" && mv "$memo.$$" "$memo"
    [ "$got" -lt "$chunk" ] && return 0
    [ "$SECONDS" -lt 20 ] || return 1
  done
}

# A cache goes cold at most an hour after its last request, and the transcript
# was written then, so a session quiet for 65 minutes is cold. A folder named
# *-hidden holds records taken out of the app's list, which it cannot rename.
if [ "${1:-}" = --titles ]; then
  find "$sessions" -name '*-hidden' -prune -o -name 'local_*.json' -type f -exec jq -r 'select(.isArchived != true and .cliSessionId != null
    and (.title // "") != "") | "\(.cliSessionId)\t\(.titleSource // "none")\t\(input_filename)\t\(.title)"' {} + 2>/dev/null |
    while IFS=$'\t' read -r id source record title; do
      # A session moved to another folder has a transcript in each.
      found=false
      for f in "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"/projects/*/"$id".jsonl; do
        [ -f "$f" ] || continue
        [ -n "$(find "$f" -mmin -65)" ] && continue 2
        found=true
      done
      [ "$found" = true ] && printf '0\t%s\ttitle\t%s\t%s\t%s\n' "$title" "$record" "$source" "$id"
    done > "$part"
  share titles "${PIPESTATUS[0]}"
  rows_for "${2:-}"
  exit 0
fi

if [ "${1:-}" = --index ]; then
  if [ -n "${2:-}" ]; then set -- -mmin "-$2"; else set --; fi
  find "$sessions" -name 'local_*.json' -type f "$@" -exec jq -r '[input_filename,
    ((.prs // []) | (map(select(.inherited != true)) + .) | .[0].prNumber // ""),
    (.title // ""), (.previousTitles // [])[]] | map(tostring | gsub("[\t\n]"; " ")) | join("\t")' {} + > "$part" 2>/dev/null
  share "$list" "$?"
  cat "$part"
  exit 0
fi

# GNU first: its -f means the file system.
if stat -c %s "$0" >/dev/null 2>&1; then stamp=(-c '%s %Y %n'); else stamp=(-f '%z %m %N'); fi

# The desktop app's record of a session says whether it is archived and where
# its title came from. A session without a record,
# such as a terminal's, has no title in the sidebar to mark. A record changes
# whenever its session does, so only those of the last hour are read.
if [ "${1:-}" = --next ]; then
  find "$memos" "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/usage-waiting" -type f -mtime +1 -delete 2>/dev/null
  known=$(find "$sessions" -name '*-hidden' -prune -o -name 'local_*.json' -mmin -65 -type f -exec jq -r '
    "\(.cliSessionId)\t\(.isArchived == true)\t\(.titleSource // "none")\t\(input_filename)\t\(.title // "")"' {} + 2>/dev/null)
  listed=$?
  record_of() {
    while IFS=$'\t' read -r key archived source record title; do [ "$key" = "$1" ] && return 0; done <<< "$known"
    return 1
  }
  rows='' given=' '
  # Newest first: a session moved to another folder has a transcript in each,
  # and the last one written is its own.
  while read -r size mtime f; do
    id=${f##*/} id=${id%.jsonl}
    case "$given" in *" $id "*) continue ;; esac
    given="$given$id "
    record_of "$id" && [ "$archived" != true ] && [ -n "$title" ] || continue
    follow_file "$f" "$size" "$mtime" || exit 75
    # Syncthing brings the other machine's transcripts too. Its sessions ran
    # in a folder this machine lacks, and only that machine can prompt them.
    kind=title
    [ -d "${cwd:-/}" ] || kind=elsewhere
    rows+="${cold:-0}"$'\t'"$title"$'\t'"$kind"$'\t'"$record"$'\t'"$source"$'\t'"$id"$'\n'
  done < <(find "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"/projects -mindepth 2 -maxdepth 2 -name '*.jsonl' -mmin -65 -type f \
    -exec stat "${stamp[@]}" {} + 2>/dev/null | sort -k2,2nr)
  printf '%s' "$rows" > "$part"
  share next "$listed"
  rows_for "${2:-}"
  exit 0
fi

[ "${1:-}" = --status ] || { echo "usage.sh --status <session id or transcript>" >&2; exit 2; }

transcript=${2:-}
if [ -n "$transcript" ] && [ ! -f "$transcript" ]; then
  for f in "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"/projects/*/"$2".jsonl; do
    # The desktop links each folder to the Mac's name for it, and the find of
    # --next follows no link. Another path here would start its read over.
    [ -f "$f" ] && [ ! -L "${f%/*}" ] && { [ ! -f "$transcript" ] || [ "$f" -nt "$transcript" ]; } && transcript=$f
  done
fi
[ -f "$transcript" ] || exit 0

read -r size mtime _ < <(stat "${stamp[@]}" "$transcript")
follow_file "$transcript" "$size" "$mtime" || exit 75
[ "${own:-0}" != 0 ] || exit 0
[ "${ends:-0}" = 0 ] || browsing || ends=0
printf '%s\n%s\n' "$own" "${ends:-0}"
