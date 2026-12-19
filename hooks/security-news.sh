#!/usr/bin/env bash

# Security news for the runtimes your recent checkouts declare: Node's
# vulnerability feed, the GitHub security advisories of php-src and
# rust-lang/rust, nginx's advisory page and Hacker News.
#
#   security-news.sh --fetch        refresh the cache; security-news/install.sh
#                                   runs this every 15 minutes
#   security-news.sh --hook         UserPromptSubmit: hand a typed prompt what
#                                   this machine has not shown yet
#   security-news.sh <YYYY-MM-DD>   print all of it since that day, every Hacker
#                                   News security story included
#
# A checkout under PROJECTS_DIR (default ~/Projects) counts when it has a commit
# in the last 30 days by the address `git config user.email` gives there. The
# cache in SECURITY_NEWS_STATE (default ~/.local/state/claude-security-news)
# keeps the advisories of the last 7 days and the Hacker News stories of 20
# points or more of the last 3 days whose title names a runtime in use. The
# first fetch on a machine counts everything it finds as shown, so only news
# after it reaches a prompt. --hook shows each item once per machine and starts
# a fetch in the background when the last one is over 30 minutes old.

set -uo pipefail

state=${SECURITY_NEWS_STATE:-$HOME/.local/state/claude-security-news}
projects=${PROJECTS_DIR:-$HOME/Projects}
mkdir -p "$state" || exit 0
words='\b(CVE-[0-9]{4}-[0-9]+|CVEs?|vulnerabilit(y|ies)|vulnerable|security (release|update|fix|advisory|patch|bug|issue)s?|exploit(s|ed|able)?|RCE|remote code execution|zero-days?|0-days?|backdoor(s|ed)?|supply[- ]chain attacks?|compromise[sd]?|hijack(ed|ing)?|worm|takeover|malware|privilege escalation|auth(entication)? bypass)\b'

day() { date -r "$1" +%F 2>/dev/null || date -d "@$1" +%F; }

runtimes() {
  local image='(node|php|rust|python|golang|nginx|mysql|postgres|ruby)' g r name me f p v
  for g in "$projects"/*/.git; do
    r=${g%/.git}
    name=$(basename "$r")
    me=$(git -C "$r" config user.email) || continue
    [ -n "$(git -C "$r" log --all -F --author="$me" --since=30.days -1 --format=%h 2>/dev/null)" ] || continue
    git -C "$r" ls-files --recurse-submodules 2>/dev/null |
      grep -E '(^|/)(Dockerfile[^/]*|\.nvmrc|\.node-version|\.python-version|composer\.json|Cargo\.toml|go\.mod)$' |
      grep -v -E '(^|/)(node_modules|vendor|alternatives|refs|examples?)/' |
      while IFS= read -r f; do
        p="$r/$f"
        [ -f "$p" ] || continue
        case "$f" in
          *Dockerfile*)
            grep -o -i -E "^[[:space:]]*(FROM[[:space:]]+(--platform=[^[:space:]]+[[:space:]]+)?|ARG[[:space:]]+[A-Z_]+=['\"]?)(docker\.io/)?(library/)?$image:[^[:space:]'\"@]+" "$p" |
              sed -E "s#^[[:space:]]*([Ff][Rr][Oo][Mm][[:space:]]+(--platform=[^[:space:]]+[[:space:]]+)?|[Aa][Rr][Gg][[:space:]]+[A-Za-z_]+=['\"]?)(docker\.io/)?(library/)?##" |
              awk -F: -v n="$name" '{print $1 "\t" $2 "\t" n}' ;;
          *.nvmrc | *.node-version) printf 'node\t%s\t%s\n' "$(tr -d ' \nv' < "$p")" "$name" ;;
          *.python-version) printf 'python\t%s\t%s\n' "$(tr -d ' \n' < "$p")" "$name" ;;
          *composer.json)
            v=$(jq -r '.require.php // empty' "$p" 2>/dev/null)
            [ -z "$v" ] || printf 'php\t%s\t%s\n' "$v" "$name" ;;
          *Cargo.toml)
            v=$(sed -n -E 's/^rust-version *= *"(.*)"/\1/p' "$p" | head -1)
            [ -z "$v" ] || printf 'rust\t%s\t%s\n' "$v" "$name" ;;
          *go.mod)
            v=$(sed -n -E 's/^go +//p' "$p" | head -1)
            [ -z "$v" ] || printf 'go\t%s\t%s\n' "$v" "$name" ;;
        esac
      done
  done | sed -E 's/^golang	/go	/' | sort -u
}

# One item per line: id, epoch, runtime, kind, rank, text, address. The rank is
# the severity of an advisory and the points of a story.

feed_node() {
  local xml i d t title link
  xml=$(curl -fsS --max-time 20 https://nodejs.org/en/feed/vulnerability.xml) || return 1
  for i in $(seq 1 20); do
    d=$(printf '%s' "$xml" | xmllint --xpath "string(//item[$i]/pubDate)" - 2>/dev/null)
    [ -n "$d" ] || break
    t=$(LC_ALL=C date -j -f '%a, %d %b %Y %T %Z' "$d" +%s 2>/dev/null || date -d "$d" +%s) || continue
    [ "$t" -ge "$1" ] || break
    title=$(printf '%s' "$xml" | xmllint --xpath "string(//item[$i]/title)" - 2>/dev/null)
    link=$(printf '%s' "$xml" | xmllint --xpath "string(//item[$i]/link)" - 2>/dev/null)
    printf 'node:%s\t%s\tnode\tadvisory\t-\t%s\t%s\n' "$link" "$t" "$title" "$link"
  done
}

feed_ghsa() {
  local rt=$1 repo=$2 since=$3 json
  json=$(gh api "repos/$repo/security-advisories?per_page=100&sort=published&direction=desc" 2>/dev/null ||
    curl -fsS --max-time 20 -H 'Accept: application/vnd.github+json' \
      "https://api.github.com/repos/$repo/security-advisories?per_page=100&sort=published&direction=desc") || return 1
  printf '%s' "$json" | jq -r --arg rt "$rt" --argjson since "$since" '
    .[] | select(.published_at != null) | (.published_at | fromdateiso8601) as $t | select($t >= $since) |
    [$rt + ":" + .ghsa_id, $t, $rt, "advisory", (.severity // "-"),
     ((.cve_id // .ghsa_id) + " " + (.summary | gsub("[\t\n]"; " ")) +
      ([.vulnerabilities[]?.patched_versions // empty] | unique |
       if length > 0 then ", patched in " + join(", ") else "" end)),
     .html_url] | @tsv'
}

feed_nginx() {
  local html known=$state/nginx-seen now page
  html=$(curl -fsS --max-time 20 https://nginx.org/en/security_advisories.html) || return 1
  now=$(date +%s)
  page=$(mktemp)
  printf '%s\n' "$html" | grep -o '<li><p>.*</p></li>' | awk '{
    t = $0; sub(/^<li><p>/, "", t); sub(/<br>.*/, "", t)
    id = t; if (match($0, /CVE-[0-9]+-[0-9]+/)) id = substr($0, RSTART, RLENGTH)
    f = ""; if (match($0, /Not vulnerable: [^<]*/)) f = substr($0, RSTART + 16, RLENGTH - 16)
    v = ""; if (match($0, /<br>Vulnerable: [^<]*/)) v = substr($0, RSTART + 16, RLENGTH - 16)
    print id "\t" t "\t" f "\t" v
  }' > "$page"
  [ -s "$page" ] || { rm -f "$page"; return 1; }
  # The page gives no dates, so an entry counts from the first fetch that saw it.
  if [ -s "$known" ]; then
    awk -F'\t' -v now="$now" 'NR == FNR {k[$1] = 1; next} !($1 in k) {print $1 "\t" now}' "$known" "$page" >> "$known"
  else
    awk -F'\t' '{print $1 "\t0"}' "$page" > "$known"
  fi
  awk -F'\t' -v since="$1" 'NR == FNR {t[$1] = $2; next} t[$1] >= since {
    print "nginx:" $1 "\t" t[$1] "\tnginx\tadvisory\t-\t" $1 " " $2 ", vulnerable " $4 ", not vulnerable " $3 "\thttps://nginx.org/en/security_advisories.html"
  }' "$known" "$page"
  rm -f "$page"
}

hn_json() {
  curl -fsS --max-time 30 \
    "https://hn.algolia.com/api/v1/search_by_date?tags=story&numericFilters=created_at_i%3E$1,points%3E%3D20&hitsPerPage=1000"
}

# Stories with a security word in the title, each with the runtimes in use that
# the title names; --all keeps the ones that name none too.
hn_items() {
  jq -r --arg w "$words" --arg rts "$2" --arg all "${3:-}" '
    {node: "node(\\.?js)?|npm", php: "php|composer|packagist", rust: "rust|cargo|crates\\.io",
     go: "golang|go 1\\.[0-9]+", python: "python|pypi", postgres: "postgres(ql)?",
     ruby: "ruby|rubygems"} as $terms |
    ($rts | split(" ") | map(select(. != ""))) as $r |
    .hits[] | select(.title | test($w; "i")) | . as $h |
    ([$r[] | select(. as $n | $h.title | test("\\b(" + ($terms[$n] // $n) + ")\\b"; "i"))] | join(",")) as $uses |
    select($uses != "" or $all != "") |
    ["hn:" + .objectID, .created_at_i, $uses, "hn", .points,
     (.title | gsub("[\t\n]"; " ")),
     ((.url // "") + " https://news.ycombinator.com/item?id=" + .objectID | ltrimstr(" "))] | @tsv' "$1"
}

uses() { cut -f1 "$1" | grep -qx "$2"; }

fetch() {
  local now old src rts
  if ! mkdir "$state/lock" 2>/dev/null; then
    [ -n "$(find "$state/lock" -maxdepth 0 -mmin +10 2>/dev/null)" ] || return 0
    rmdir "$state/lock" 2>/dev/null
    mkdir "$state/lock" 2>/dev/null || return 0
  fi
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"; rmdir "$state/lock"' EXIT
  now=$(date +%s)
  runtimes > "$tmp/runtimes"
  : > "$tmp/failed"
  old="$state/items.tsv"
  for src in node php rust nginx hn; do
    case "$src" in hn) ;; *) uses "$tmp/runtimes" "$src" || continue ;; esac
    case "$src" in
      node) feed_node $((now - 7 * 86400)) ;;
      php) feed_ghsa php php/php-src $((now - 7 * 86400)) ;;
      rust) feed_ghsa rust rust-lang/rust $((now - 7 * 86400)) ;;
      nginx) feed_nginx $((now - 7 * 86400)) ;;
      hn)
        rts=$(cut -f1 "$tmp/runtimes" | sort -u | tr '\n' ' ')
        hn_json $((now - 3 * 86400)) > "$tmp/hn.json" && hn_items "$tmp/hn.json" "$rts" ;;
    esac > "$tmp/$src" || {
      echo "$src" >> "$tmp/failed"
      grep "^$src:" "$old" > "$tmp/$src" 2>/dev/null
    }
  done
  cat "$tmp"/node "$tmp"/php "$tmp"/rust "$tmp"/nginx "$tmp"/hn 2>/dev/null > "$tmp/items"
  [ -f "$state/seen" ] || cut -f1 "$tmp/items" > "$state/seen"
  mv "$tmp/runtimes" "$state/runtimes.tsv"
  mv "$tmp/items" "$state/items.tsv"
  mv "$tmp/failed" "$state/failed"
  touch "$state/fetched"
}

hook() {
  local prompt now new rts
  prompt=$(jq -r '.prompt // "" | gsub("<(?<t>system-reminder)[\\s>][\\s\\S]*?</\\k<t>\\s*>"; "")
    | gsub("^\\s+|\\s+$"; "")' 2>/dev/null)
  case "$prompt" in
    '' | '<task-notification'* | '<cross-session-message'* | '<agent-message'* | '<teammate-message'* | \
      'Background (from the session that started this one)'* | 'Run these prompt files one after another'*) exit 0 ;;
  esac
  if [ -z "$(find "$state/fetched" -mmin -30 2>/dev/null)" ] && [ ! -d "$state/lock" ]; then
    (trap '' HUP; exec "$0" --fetch) </dev/null >/dev/null 2>&1 &
  fi
  [ -s "$state/items.tsv" ] && [ -f "$state/seen" ] || exit 0
  now=$(date +%s)
  new=$(awk -F'\t' -v c=$((now - 7 * 86400)) 'FILENAME == ARGV[1] {s[$1] = 1; next} !($1 in s) && $2 >= c' \
    "$state/seen" "$state/items.tsv")
  [ -n "$new" ] || exit 0
  printf '%s\n' "$new" | cut -f1 >> "$state/seen"
  rts=$(printf '%s\n' "$new" | cut -f3 | tr ',' '\n' | sort -u)
  {
    echo "Security news this machine has not shown yet, from ~/.claude/hooks/security-news.sh:"
    # The worst three advisories of each runtime, then a count of the rest.
    printf '%s\n' "$new" | awk -F'\t' -v OFS='\t' '{
        print ($5 == "critical" ? 0 : $5 == "high" ? 1 : $5 == "medium" ? 2 : $5 == "low" ? 3 : 4), $0
      }' | sort -t "$(printf '\t')" -k5,5 -k4,4 -k1,1n -k3,3nr | cut -f2- | awk -F'\t' '
      $4 == "hn" { print "- Hacker News, " $5 " points, names " $3 ": " $6 " " $7; next }
      { n[$3]++; if (n[$3] <= 3) print "- " $3 " advisory" ($5 != "-" ? ", " $5 : "") ": " $6 " " $7
        else { rest[$3, $5]++; sevs[$5] = 1 } }
      END {
        list["php"] = "https://github.com/php/php-src/security/advisories"
        list["rust"] = "https://github.com/rust-lang/rust/security/advisories"
        list["node"] = "https://nodejs.org/en/blog/vulnerability"
        list["nginx"] = "https://nginx.org/en/security_advisories.html"
        split("critical high medium low -", order, " ")
        for (r in n) if (n[r] > 3) {
          s = ""
          for (i = 1; i <= 5; i++) if (rest[r, order[i]]) s = s (s == "" ? "" : ", ") rest[r, order[i]] " " (order[i] == "-" ? "unrated" : order[i])
          print "- and " n[r] - 3 " more " r " advisories (" s "): " list[r]
        }
      }'
    echo "What the checkouts declare, per runtime:"
    printf '%s\n' "$rts" | while IFS= read -r r; do
      [ -n "$r" ] || continue
      awk -F'\t' -v r="$r" '$1 == r {v[$2] = v[$2] (v[$2] == "" ? "" : ", ") $3}
        END {s = ""; for (k in v) s = s (s == "" ? "" : "; ") k " in " v[k]; if (s != "") print "- " r ": " s}' \
        "$state/runtimes.tsv"
    done
    [ ! -s "$state/failed" ] || echo "Feeds the last fetch could not read: $(tr '\n' ' ' < "$state/failed")"
    echo "Whatever the prompt is about, the closing message names each item right after its answer," \
      "with its link: what it is, its fixed versions, and per checkout the version its files give," \
      "read against the affected versions on the advisory's own page as affected or not, or as not" \
      "checked where someone else builds what runs in production. A story that touches no version" \
      "in use gets a few words saying so."
  } | jq -Rs '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: .}}'
}

report() {
  local from=$1 since rts found=0 src
  since=$(date -j -f '%F %T' "$from 00:00:00" +%s 2>/dev/null || date -d "$from 00:00:00" +%s) || exit 2
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  runtimes > "$tmp/runtimes"
  echo "Runtimes in checkouts with a commit of yours in the last 30 days:"
  awk -F'\t' '{v[$1] = v[$1] (index(" " v[$1] ",", " " $2 ",") ? "" : " " $2 ","); c[$1] = c[$1] (index(" " c[$1] ",", " " $3 ",") ? "" : " " $3 ",")}
    END {for (k in v) {sub(/,$/, "", v[k]); sub(/,$/, "", c[k]); print "  " k ":" v[k] " in" c[k]}}' "$tmp/runtimes" | sort
  echo
  echo "Advisories published since $from 00:00:"
  for src in node php rust nginx; do
    uses "$tmp/runtimes" "$src" || continue
    case "$src" in
      node) feed_node "$since" ;;
      php) feed_ghsa php php/php-src "$since" ;;
      rust) feed_ghsa rust rust-lang/rust "$since" ;;
      nginx) feed_nginx "$since" ;;
    esac > "$tmp/$src" || { echo "  $src  feed failed"; continue; }
    [ -s "$tmp/$src" ] || continue
    found=1
    while IFS="$(printf '\t')" read -r _ t rt _ rank text url; do
      printf '  %s  %s  %s%s  %s\n' "$rt" "$(day "$t")" "$([ "$rank" = - ] || printf '%s  ' "$rank")" "$text" "$url"
    done < "$tmp/$src"
  done
  [ "$found" = 1 ] || echo "  none"
  echo
  echo "Hacker News stories since $from 00:00, 20 points or more, a security word in the title:"
  if hn_json "$since" > "$tmp/hn.json"; then
    rts=$(cut -f1 "$tmp/runtimes" | sort -u | tr '\n' ' ')
    hn_items "$tmp/hn.json" "$rts" --all | sort -t "$(printf '\t')" -k5,5nr | awk -F'\t' '{
      print "  " $5 " p" ($3 != "" ? "  [uses: " $3 "]" : "") "  " $6 "  " $7}'
    echo "  ($(jq '.hits | length' "$tmp/hn.json") stories of 20 points or more read)"
  else
    echo "  Hacker News search failed"
  fi
}

case "${1:-}" in
  --fetch) fetch ;;
  --hook) hook ;;
  [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) report "$1" ;;
  *) sed -n '3,12p' "$0" >&2; exit 2 ;;
esac
