#!/usr/bin/env bash

# Prints the theme-examples backdrop this machine has room for, or none.
# On a Mac none off the charger, and on it until the battery has reached 80%. A
# charge limit of 80% lets it sag a little, so it stays ready down to 75%.
# On Linux none with a battery or without nvidia-smi, which reads the GPU.
# From there, the heaviest dark theme whose GPU share fits beside the other
# apps, as measured on an M5 MacBook Air with theme-examples 0.6.0:
#   deep-water 73%, aurora 67%, ember 64%, vector-range 42%,
#   dither-dunes-night 22%, braille-stars 13%, departure-board 9%
# Themes of about the same share take turns of 30 minutes by the clock.
# A lighter one shows at once, a heavier one after five calm minutes.
# Every open session asks. One at a time measures, the others get its answer.

set -u
root=${THEME_BY_CHARGE_ROOT:-}
os=$(uname)
case $os in
  Darwin) ;;
  Linux)
    if ! command -v nvidia-smi >/dev/null || compgen -G "$root/sys/class/power_supply/BAT*" >/dev/null; then
      echo none
      exit
    fi ;;
  *) echo none; exit ;;
esac

dir=${THEME_BY_CHARGE_DIR:-$HOME/.cache/theme-by-charge}
fresh=25 calm=300 turn=1800 pause=${THEME_BY_CHARGE_PAUSE:-3}
themes=(none 'departure-board braille-stars' dither-dunes-night vector-range 'deep-water aurora ember')
mkdir -p "$dir" || exit 1
now=$(date +%s)

at=0 level=0 ready=0 since=0
[ -r "$dir/state" ] && read -r at level ready since <"$dir/state"

answer() {
  local turns
  read -ra turns <<<"${themes[$level]}"
  echo "${turns[now / turn % ${#turns[@]}]}"
  exit
}

save() {
  echo "$now $level $ready $since" >"$dir/state.$$" && mv "$dir/state.$$" "$dir/state"
}

[ $((now - at)) -lt "$fresh" ] && answer
if ! mkdir "$dir/lock" 2>/dev/null; then
  locked=$(stat -c %Y "$dir/lock" 2>/dev/null || stat -f %m "$dir/lock" 2>/dev/null || echo "$now")
  [ $((now - locked)) -gt 60 ] && rmdir "$dir/lock" 2>/dev/null
  answer
fi
trap 'rmdir "$dir/lock" 2>/dev/null' EXIT

was=$ready
if [ "$os" = Linux ]; then
  ready=1
else
  power=$(pmset -g batt)
  percent=$(grep -oE '[0-9]+%' <<<"$power" | head -1)
  percent=${percent%\%}
  if [[ $power != *"'AC Power'"* ]] || [ "${percent:-0}" -lt 75 ]; then
    ready=0
  elif [ "$percent" -ge 80 ]; then
    ready=1
  fi
fi

if [ "$ready" = 0 ]; then
  level=0 since=0
  rm -f "$dir/gpu"
  save
  answer
fi

# A theme draws in the Claude app, whose own share would argue against it.
gpu_times() {
  ioreg -r -c AGXDeviceUserClient -w 0 | awk '
    /"IOUserClientCreator"/ { mine = /"pid [0-9]+, Claude/; match($0, /pid [0-9]+/); pid = substr($0, RSTART + 4, RLENGTH - 4) }
    /"AppUsage"/ && !mine {
      while (match($0, /"accumulatedGPUTime"=[0-9]+/)) {
        time[pid] += substr($0, RSTART + 21, RLENGTH - 21)
        $0 = substr($0, RSTART + RLENGTH)
      }
    }
    END { for (pid in time) printf "%s %.0f\n", pid, time[pid] }'
}

mac_load() {
  local seconds
  seconds=$((now - at))
  if [ ! -s "$dir/gpu" ] || [ "$seconds" -gt 120 ]; then
    gpu_times >"$dir/gpu"
    sleep "$pause"
    seconds=$pause
  fi
  gpu_times >"$dir/gpu.new"
  gpu=$(awk -v seconds="$seconds" '
    NR == FNR { before[$1] = $2; next }
    $2 > before[$1] { spent += $2 - before[$1] }
    END { printf "%d", spent / seconds / 1e7 }' "$dir/gpu" "$dir/gpu.new")
  mv "$dir/gpu.new" "$dir/gpu"
  cpu=$(ps -A -o %cpu=,comm= | awk -v cores="$(sysctl -n hw.ncpu)" '
    !/\/Claude\.app\// { used += $1 }
    END { printf "%d", used / cores }')
}

# Processor ticks spent by all programs, ticks passed, and ticks spent by the app.
ticks() {
  awk '/^cpu / { print $2 + $3 + $4 + $7 + $8, $2 + $3 + $4 + $5 + $6 + $7 + $8; exit }' "$root/proc/stat"
  for pid in $app; do cat "$root/proc/$pid/stat" 2>/dev/null; done | awk '{ spent += $14 + $15 } END { print spent + 0 }'
}

linux_load() {
  local app before shares
  app=$(pgrep -f '^/usr/lib/claude-desktop/' | tr '\n' ' ')
  before=$(ticks | tr '\n' ' ')
  shares=$(nvidia-smi pmon -c 3 -s u)
  cpu=$(echo "$before $(ticks | tr '\n' ' ')" | awk '{
    used = $4 - $1 - ($6 - $3)
    printf "%d", (used > 0 && $5 > $2 ? 100 * used / ($5 - $2) : 0) }')
  gpu=$(awk -v app=" $app " '
    $4 ~ /^[0-9]+$/ && !index(app, " " $2 " ") { spent += $4 }
    END { printf "%d", spent / 3 }' <<<"$shares")
}

if [ "$os" = Linux ]; then linux_load; else mac_load; fi
busy=$((cpu > gpu ? cpu : gpu))

heaviest() {
  if [ "$1" -lt 25 ]; then echo 4
  elif [ "$1" -lt 50 ]; then echo 3
  elif [ "$1" -lt 75 ]; then echo 2
  elif [ "$1" -lt 90 ]; then echo 1
  else echo 0
  fi
}

# A heavier one needs five points to spare, or a load near a limit flips it back and forth.
fits=$(heaviest "$busy") roomy=$(heaviest $((busy + 5)))
if [ "$was" = 0 ] || [ "$fits" -lt "$level" ]; then
  level=$fits since=0
elif [ "$roomy" -le "$level" ]; then
  since=0
elif [ "$since" = 0 ]; then
  since=$now
elif [ $((now - since)) -ge "$calm" ]; then
  level=$roomy since=0
fi
save
answer
