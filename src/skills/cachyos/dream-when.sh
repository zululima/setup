#!/usr/bin/env bash
# Prints the latest time to type dream on this machine for its weekly Claude limit to end at about
# 99% used at the weekly reset. The user's own work is kept back as dream.js keeps it for a bare
# run, at the highest own pace of this week and the three before it. A run spends at the rate its
# runs here of 5 hours or more spent, waits for 5-hour windows included, and before any such run
# at the weekly points per 5-hour window its last 6 runs measured, as dream.js estimates it.

set -u

claude="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
limits="$claude/plan-limits.json"
weeks="$claude/dream/weekly-usage.jsonl"
history="$claude/dream/usage-history.jsonl"

if ! jq -e '.windows[] | select(.label | test("all models"; "i"))' "$limits" >/dev/null 2>&1; then
  echo "dream-when: no weekly limit in $limits, which a session's status line or the usage mod writes"
  exit 1
fi

jq -rn --slurpfile limits "$limits" \
  --slurpfile weeks <(cat "$weeks" 2>/dev/null) \
  --slurpfile runs <(jq -c 'select(.ledger) | {machine, runId, time, ledger}' "$history" 2>/dev/null) \
  --argjson now "$(date +%s)" '
def epoch: sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601;
def weekly: [.windows[]? | select(.label | test("all models"; "i"))][0];
def clock: strflocaltime("%a %H:%M");
def one: . * 10 | round / 10;

$limits[0] as $l | $l.machine as $m | ($l | weekly) as $card
| ($card.resetsEpoch // ($card.resetsAt | epoch)) as $reset
| ($l.writtenEpoch // $now) as $read

# Weekly points a full 5-hour window gives a dream run, from the ledgers of its last 6 runs here.
| [$runs[] | select(.machine == $m)] | .[-6:]
| [.[].ledger | to_entries[].value | to_entries[]] as $deltas
| ([$deltas[] | select(.key | test("hour"; "i")) | .value.delta] | add // 0) as $five
| ([$deltas[] | select(.key | test("all models"; "i")) | .value.delta] | add // 0) as $week
| (if $five >= 20 then 100 * $week / $five else 20 end) as $perWindow

# Each run here from its start in the history to its end reading in the weekly file.
| [$runs[] | select(.machine == $m and .runId != null and .time != null)
    | . as $r | $weeks[] | select(.machine == $m and .runId == $r.runId and (.dreamSpent // 0) > 0)
    | {hours: (((.readAt | epoch) - ($r.time | epoch)) / 3600), spent: (.dreamSpent | tonumber)}
    | select(.hours >= 5)] as $long
| ($long | map(.hours) | add // 0) as $longHours
| ($long | map(.spent) | add // 0) as $longSpent

# The user own points a day: each week last reading before a mid-week reset, less what dream runs
# spent by then, over the days since that week began, the highest of the four latest weeks.
| ([$weeks[] | select(.machine == $m or .machine == null) | . as $r | ($r | weekly) as $w
    | select($w != null)
    | {ends: ($r.weekEnds | epoch), at: ($r.readAt | epoch), used: $w.percentUsed,
       spent: (($r.dreamSpent // 0) | tonumber)}]
   + [{ends: $reset, at: $now, used: $card.percentUsed, spent: 0}]
   | group_by(.ends / 3600 | round) | sort_by(-(.[0].ends))[:4]
   | map({ends: .[0].ends, pace: (sort_by(.at) | reduce .[] as $x ({top: -1, spent: 0, pace: null, stop: false};
       if .stop or $x.used < .top then .stop = true
       else .top = $x.used | .spent += $x.spent
         | (($x.at - ($x.ends - 604800)) / 86400) as $days
         | if $days >= 1 then .pace = ([0, $x.used - .spent] | max) / $days else . end
       end) | .pace)})) as $paces
| ([$paces[].pace | select(. != null)] | max) as $heavy
| ([$paces[] | select(((.ends - $reset) | fabs) < 3600) | .pace | select(. != null)][0] // $heavy) as $light

| ($reset - 75 * 60 - 11 * 60) as $lastStart
| (if $longHours > 0 then $longSpent / $longHours else $perWindow / 5 end) as $perHour
| (([0, $reset - $now] | max) / 86400) as $daysLeft
| def fill($pace): 99 - $card.percentUsed - $pace * $daysLeft;
  def start($pace): $lastStart - fill($pace) / $perHour * 3600;
  def plan($pace): "\(fill($pace) | one) points to fill in \(fill($pace) / $perHour | one) h";
"Weekly limit \($card.percentUsed)% used at \($read | clock), resets \($reset | clock), last dream start \($lastStart | clock). "
  + (if $longHours > 0 then "A dream run here spends about \($perHour | one) weekly points an hour: \($longSpent | one) in \($longHours | one) h over its \($long | length) runs of 5 hours or more. "
     else "A dream run spends about \($perWindow | one) weekly points per 5-hour window here, \($perHour | one) an hour, with no run of 5 hours or more measured. " end)
  + (if $heavy == null then "No reading of this machine from a week\u0027s second day on, so no own pace is measured: a bare run dreams only from the day before the reset, and one typed now stops. "
       + (if start(0) <= $now then "Start dream now: " else "Type dream by \(start(0) | clock): " end) + plan(0) + "."
     elif $now > $lastStart then "The last start has passed: a run started now spends nothing of this week."
     elif fill($light) <= 0 then "Nothing to fill: own work at \($light | one) a day uses the rest, so no dream run is needed before the reset."
     elif start($light) <= $now then "Start dream now: with own work at this week\u0027s \($light | one) a day, \(plan($light)), and a run started now fills about \((($lastStart - $now) / 3600 * $perHour) | one) of them."
     else "Type dream by \(start($light) | clock): with own work at this week\u0027s \($light | one) a day, \(plan($light))."
       + (if $heavy > $light then " At the heaviest own pace of the last four weeks, \($heavy | one) a day, " + (if fill($heavy) <= 0 then "nothing would be left to fill." else "by \(start($heavy) | clock), \(plan($heavy))." end) else "" end)
     end)
  + (($reset - 86400) as $eve | if $heavy != null and fill($light) > 0
       and ($now | strflocaltime("%F")) < ($eve | strflocaltime("%F")) then
       " A bare run typed before \($eve | strflocaltime("%a")) keeps \($heavy | one) a day back for own work and stops there, so once it ends, type dream again on \($eve | strflocaltime("%a")), when a run keeps back only what the reset morning needs."
     else "" end)
'
