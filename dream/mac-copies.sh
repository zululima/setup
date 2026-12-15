#!/usr/bin/env bash
# Copies what the dream workflow's battery and doctor sources read on the Mac into
# ~/.claude/dream/mac/, which the file sync carries to the other machines that share ~/.claude, so
# a dream run there covers the Mac's battery and Claude Code install too. gm on the Mac runs it
# bare; on any other system it does nothing.
#   powerlog/<date>.sqlite.gz  the rows of PowerLog's tables PLBatteryAgent_EventBackward_Battery
#                              and PLCoalitionAgent_EventInterval_CoalitionInterval from that day
#   pmset-log/<date>.txt.gz    the lines of pmset -g log dated that day
#   energy/<date>.jsonl.gz     the energy sampler's file of that day, and sampler-tail.log
#   pmset-now.txt              pmset -g, pmset -g batt and pmset -g assertions as the run found them
#   doctor.txt                 claude --version and claude doctor
#   exported.json              when the run ended, its first day and the steps that failed
# Dates are local. Each run writes again the days since the day before the last run, today's up
# to now, at most 14 days back, and removes the files of days older than that.
# Runs on macOS's bash 3.2 and BSD tools.
set -u
[ "$(uname -s)" = Darwin ] || { echo "mac-copies: not a Mac, nothing to copy"; exit 0; }
out=~/.claude/dream/mac
powerlog=${MAC_COPIES_POWERLOG:-/private/var/db/powerlog/Library/BatteryLife}
energy=${MAC_COPIES_ENERGY:-$HOME/Library/Logs/claude-energy}
tables="PLBatteryAgent_EventBackward_Battery PLCoalitionAgent_EventInterval_CoalitionInterval"
keep=14
errors=""
fail() { echo "mac-copies: $1" >&2; errors="$errors${errors:+,}\"$1\""; }

day() { perl -MPOSIX -e 'print strftime("%Y-%m-%d", localtime(time - 86400 * $ARGV[0]))' "$1"; }
start_of() { perl -MPOSIX -e '@d = split /-/, $ARGV[0]; print mktime(0, 0, 0, $d[2], $d[1] - 1, $d[0] - 1900, 0, 0, -1)' "$1"; }
next_day() { perl -MPOSIX -e '@d = split /-/, $ARGV[0]; print strftime("%Y-%m-%d", localtime(mktime(12, 0, 0, $d[2] + 1, $d[1] - 1, $d[0] - 1900, 0, 0, -1)))' "$1"; }

today=$(day 0)
oldest=$(day $((keep - 1)))
last=$(sed -n 's/.*"at":"\([0-9-]*\)T.*/\1/p' "$out/exported.json" 2>/dev/null)
from=$oldest
if [ -n "$last" ]; then
  back=$(perl -MPOSIX -e '@d = split /-/, $ARGV[0]; print strftime("%Y-%m-%d", localtime(mktime(12, 0, 0, $d[2] - 1, $d[1] - 1, $d[0] - 1900, 0, 0, -1)))' "$last")
  [[ $back > $from ]] && from=$back
fi
days=""
d=$from
while ! [[ $d > $today ]]; do days="$days $d"; d=$(next_day "$d"); done

mkdir -p "$out/powerlog" "$out/pmset-log" "$out/energy"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/mac-copies.XXXXXX") || exit 1
trap 'rm -rf "$tmp"' EXIT

# PowerLog keeps the current day in CurrentPowerlog.PLSQL and earlier days in gzipped archives,
# each named by the day it was archived. sqlite3 reads only copies, never the files powerd writes.
current=""
if cp "$powerlog"/CurrentPowerlog.PLSQL* "$tmp/" 2>/dev/null; then
  current="$tmp/CurrentPowerlog.PLSQL"
else
  fail "PowerLog copy refused or missing in $powerlog"
fi
archives=""
for a in "$powerlog"/Archives/powerlog_*.PLSQL.gz; do
  [ -e "$a" ] || continue
  stamp=$(basename "$a" | sed -n 's/^powerlog_\([0-9]*-[0-9]*-[0-9]*\)_.*/\1/p')
  [ -n "$stamp" ] && ! [[ $stamp < $from ]] || continue
  gunzip -c "$a" > "$tmp/$(basename "$a" .gz)" && archives="$archives $stamp:$tmp/$(basename "$a" .gz)"
done
for d in $days; do
  lo=$(start_of "$d"); d2=$(next_day "$(next_day "$d")"); hi=$(start_of "$(next_day "$d")")
  dbs=$current
  for a in $archives; do
    ! [[ ${a%%:*} < $d ]] && ! [[ ${a%%:*} > $d2 ]] && dbs="$dbs ${a#*:}"
  done
  [ -n "$dbs" ] || continue
  db="$tmp/$d.sqlite"
  for t in $tables; do
    sql="$tmp/$d.$t.sql"; sel=""; n=0
    for src in $dbs; do
      sqlite3 "$src" "SELECT 1 FROM $t LIMIT 0" 2>/dev/null || continue
      n=$((n + 1))
      echo "ATTACH '$src' AS s$n;" >> "$sql"
      sel="$sel${sel:+ UNION }SELECT * FROM s$n.$t WHERE timestamp >= $lo AND timestamp < $hi"
    done
    [ -n "$sel" ] || { fail "no PowerLog copy for $d has the table $t"; continue; }
    echo "CREATE TABLE $t AS $sel;" >> "$sql"
    sqlite3 "$db" < "$sql" || fail "PowerLog table $t of $d did not copy"
  done
  rows=$(for t in $tables; do sqlite3 "$db" "SELECT count(*) FROM $t" 2>/dev/null; done | awk '{ n += $1 } END { print n + 0 }')
  [ "$rows" -gt 0 ] && gzip -c "$db" > "$out/powerlog/$d.sqlite.gz"
done

if pmset -g log > "$tmp/pmset.log" 2>/dev/null; then
  awk -v from="$from" -v dir="$tmp" '$1 ~ /^20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ && $1 >= from { print > (dir "/pm-" $1) }' "$tmp/pmset.log"
  for d in $days; do [ -e "$tmp/pm-$d" ] && gzip -c "$tmp/pm-$d" > "$out/pmset-log/$d.txt.gz"; done
else
  fail "pmset -g log failed"
fi
{ echo "# pmset -g"; pmset -g; echo; echo "# pmset -g batt"; pmset -g batt; echo; echo "# pmset -g assertions"; pmset -g assertions; } > "$out/pmset-now.txt" 2>&1

found=0
for d in $days; do
  [ -e "$energy/$d.jsonl" ] && gzip -c "$energy/$d.jsonl" > "$out/energy/$d.jsonl.gz" && found=1
done
[ "$found" = 1 ] || fail "no energy sampler files in $energy since $from"
tail -n 50 "$energy/sampler.log" > "$out/energy/sampler-tail.log" 2>/dev/null

cc=${CLAUDE_CODE_EXECPATH:-$(command -v claude)}
if [ -n "$cc" ]; then
  { echo "# $cc --version"; "$cc" --version < /dev/null; echo; echo "# $cc doctor"
    perl -e 'alarm 120; exec @ARGV' "$cc" doctor < /dev/null; } 2>&1 |
    sed "$(printf 's/\033\\[[0-9;?]*[A-Za-z]//g')" > "$out/doctor.txt"
else
  fail "no claude command found"
fi

for dir in powerlog pmset-log energy; do
  for f in "$out/$dir"/*.gz; do
    [ -e "$f" ] || continue
    [[ $(basename "$f" | cut -c1-10) < $oldest ]] && rm -f "$f"
  done
done
printf '{"host":"%s","at":"%s","from":"%s","errors":[%s]}\n' "$(uname -n | cut -d. -f1)" \
  "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$from" "$errors" > "$out/exported.json"
echo "mac-copies: wrote $(echo $days | wc -w | tr -d ' ') days from $from into ~/.claude/dream/mac${errors:+, with errors: $errors}"
