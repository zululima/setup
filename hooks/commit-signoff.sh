#!/usr/bin/env bash

# Claude Code PreToolUse hook for Bash. Refuses a git commit whose sign-off
# does not match what its repository asks for. A repository asks for one when
# it has .github/dco.yml, or when a contributing guide or a file in
# .github/workflows names a DCO, the Developer Certificate of Origin, a
# Signed-off-by trailer or --signoff. There a commit needs -s, --signoff or a
# Signed-off-by line with the address git config gives; anywhere else it
# carries none of the three, and a test's trailer for another person goes
# through. The repository comes from git -C, taken over each word of a for
# loop whose variable it names, else from the last cd before the commit or
# the working directory. The message comes from -F <file>, --file, a heredoc
# after -F -, -m, --trailer, or HEAD for an --amend that gives none. A commit
# whose repository or message it cannot read goes through. It backs the
# sign-off rule in the commit-messages skill.

set -u

command -v jq >/dev/null 2>&1 || exit 0
command -v git >/dev/null 2>&1 || exit 0
input="$(cat)"
cmd="$(jq -r '.tool_input.command // empty' <<<"$input" 2>/dev/null)" || exit 0
case "$cmd" in
  *git*commit*) ;;
  *) exit 0 ;;
esac
cwd="$(jq -r '.cwd // empty' <<<"$input" 2>/dev/null)"
[ -n "$cwd" ] || cwd="$PWD"

ask_re='(^|[^[:alnum:]_])dco([^[:alnum:]_]|$)|signed-off-by|developer certificate of origin|--signoff'
token="(\"[^\"]*\"|'[^']*'|[^[:space:]()]+)"
var_re='\$\{?([A-Za-z_][A-Za-z0-9_]*)\}?'
nl=$'\n'
soh=$'\001'

# The command less its heredoc bodies, cut into simple commands at each ;, &
# and | outside quotes, one per line, a newline inside quotes kept as \001.
segments=()
while IFS= read -r seg; do
  segments+=("$seg")
done < <(printf '%s\n' "$cmd" | awk -v sq="'" '
  BEGIN {
    re = "(^|[^<])<<-?[ \t]*[\"" sq "]?[A-Za-z_][A-Za-z0-9_]*"
    pre = "^[^<]?<<-?[ \t]*[\"" sq "]?"
  }
  delim != "" { line = $0; sub(/^\t+/, "", line); if (line == delim) delim = ""; next }
  {
    if (match($0, re)) { d = substr($0, RSTART, RLENGTH); sub(pre, "", d); opener = d } else opener = ""
    n = length($0)
    for (i = 1; i <= n; i++) {
      c = substr($0, i, 1)
      if (esc) { seg = seg c; esc = 0; continue }
      if (q == sq) { seg = seg c; if (c == sq) q = ""; continue }
      if (c == "\\") { seg = seg c; esc = 1; continue }
      if (q == "\"") { seg = seg c; if (c == "\"") q = ""; continue }
      if (c == sq || c == "\"") { q = c; seg = seg c; continue }
      if (c == ";" || c == "&" || c == "|") { print seg; seg = ""; continue }
      seg = seg c
    }
    if (esc) { esc = 0; seg = substr(seg, 1, length(seg) - 1) " " }
    else if (q != "") seg = seg "\001"
    else { print seg; seg = "" }
    if (opener != "") delim = opener
  }
  END { if (seg != "") print seg }')

heredoc_body() {
  printf '%s\n' "$cmd" | awk -v sq="'" '
    BEGIN {
      re = "(^|[^<])<<-?[ \t]*[\"" sq "]?[A-Za-z_][A-Za-z0-9_]*"
      pre = "^[^<]?<<-?[ \t]*[\"" sq "]?"
    }
    started { line = $0; sub(/^\t+/, "", line); if (line == delim) exit; print; next }
    /commit/ && match($0, re) { d = substr($0, RSTART, RLENGTH); sub(pre, "", d); delim = d; started = 1 }'
}

unquote() {
  local v="$1"
  case "$v" in
    \"*\") v="${v#\"}"; v="${v%\"}" ;;
    \'*\') v="${v#\'}"; v="${v%\'}" ;;
  esac
  printf '%s' "$v"
}

toks=()
tokenize() {
  local rest="$1"
  toks=()
  while :; do
    rest="${rest#"${rest%%[![:space:]()\{\}]*}"}"
    [ -n "$rest" ] || break
    if [[ $rest =~ ^$token ]]; then
      toks+=("$(unquote "${BASH_REMATCH[0]}")")
      rest="${rest:${#BASH_REMATCH[0]}}"
    else
      rest="${rest:1}"
    fi
  done
}

vnames=()
vvals=()
expand() {
  local v="$1" name val m pre post k found guard=0
  case "$v" in
    '~') v="$HOME" ;;
    '~/'*) v="$HOME/${v#'~/'}" ;;
  esac
  while [[ $v =~ $var_re ]]; do
    guard=$((guard + 1))
    [ "$guard" -le 20 ] || return 1
    m="${BASH_REMATCH[0]}"
    name="${BASH_REMATCH[1]}"
    found=0
    if [ "$name" = HOME ]; then
      val="$HOME"
      found=1
    else
      for ((k = ${#vnames[@]} - 1; k >= 0; k--)); do
        if [ "${vnames[k]}" = "$name" ]; then
          val="${vvals[k]}"
          found=1
          break
        fi
      done
    fi
    [ "$found" = 1 ] || return 1
    pre="${v%%"$m"*}"
    post="${v#*"$m"}"
    v="$pre$val$post"
  done
  case "$v" in
    *'`'* | *'$'*) return 1 ;;
  esac
  printf '%s' "$v"
}

setvar() {
  local v
  v="$(expand "$(unquote "$2")")" || return 0
  vnames+=("$1")
  vvals+=("$v")
}

asks() {
  local top="$1" f hit text
  if [ -f "$top/.github/dco.yml" ]; then
    printf '%s' ".github/dco.yml"
    return 0
  fi
  for f in "$top"/[Cc][Oo][Nn][Tt][Rr][Ii][Bb][Uu][Tt][Ii][Nn][Gg]* \
    "$top"/.github/[Cc][Oo][Nn][Tt][Rr][Ii][Bb][Uu][Tt][Ii][Nn][Gg]* \
    "$top"/docs/[Cc][Oo][Nn][Tt][Rr][Ii][Bb][Uu][Tt][Ii][Nn][Gg]* \
    "$top"/.github/workflows/*; do
    [ -f "$f" ] || continue
    hit="$(grep -n -i -E -m 1 -- "$ask_re" "$f" 2>/dev/null)" || continue
    text="${hit#*:}"
    text="${text#"${text%%[![:space:]]*}"}"
    printf '%s line %s ("%.60s")' "${f#"$top"/}" "${hit%%:*}" "$text"
    return 0
  done
  return 1
}

cur="$cwd"
loopvar=""
loopvals=()
refusals=""

# One commit, with the loop variable bound when the loop names it.
check_one() {
  local d c f top msg="" known=0 has="$sflag" email where name
  d="$(expand "$cur")" || return 0
  for c in ${cdirs[@]+"${cdirs[@]}"}; do
    c="$(expand "$c")" || return 0
    case "$c" in
      /*) d="$c" ;;
      *) d="$d/$c" ;;
    esac
  done
  case "$d" in
    /*) ;;
    *) d="$cwd/$d" ;;
  esac
  top="$(git -C "$d" rev-parse --show-toplevel 2>/dev/null)" || return 0
  [ -n "$top" ] || return 0
  if [ "$reuse" = 1 ]; then
    known=0
  elif [ -n "$fraw" ]; then
    if [ "$fraw" = - ]; then
      msg="$(heredoc_body)"
      [ -n "$msg" ] && known=1
    elif f="$(expand "$fraw")"; then
      case "$f" in
        /*) ;;
        *) f="$d/$f" ;;
      esac
      [ -f "$f" ] && msg="$(cat "$f")" && known=1
    fi
  elif [ "$mset" = 1 ]; then
    [ "$mknown" = 1 ] && msg="$mmsg" && known=1
  elif [ "$amend" = 1 ]; then
    msg="$(git -C "$d" log -1 --format=%B 2>/dev/null)" && known=1
  fi
  msg="$msg$nl$trailers"
  email="$(git -C "$top" config user.email 2>/dev/null)"
  if printf '%s\n' "$msg" | grep -Ei '^[[:space:]]*signed-off-by:' |
    grep -iqF -- "${email:-@}"; then
    has=1
  fi
  name="${top##*/}"
  if where="$(asks "$top")"; then
    [ "$has" = 0 ] && [ "$known" = 1 ] &&
      refusals="$refusals  $name asks for a sign-off in $where, and the commit has none.$nl"
  else
    [ "$has" = 1 ] &&
      refusals="$refusals  $name asks for none in its contributing guide or CI, and the commit carries one.$nl"
  fi
  return 0
}

addmsg() {
  local v="${1//$soh/$nl}"
  mset=1
  case "$v" in
    *'$'* | *'`'*) mknown=0 ;;
  esac
  if [ -n "$mmsg" ]; then mmsg="$mmsg$nl$nl$v"; else mmsg="$v"; fi
}

check_commit() {
  local i="$1" nt=${#toks[@]} j t k ch rest raw val n
  cdirs=()
  j=$((i + 1))
  while [ "$j" -lt "$nt" ]; do
    t="${toks[j]}"
    case "$t" in
      -C) cdirs+=("${toks[j + 1]:-}"); j=$((j + 2)) ;;
      -C?*) cdirs+=("${t#-C}"); j=$((j + 1)) ;;
      -c) j=$((j + 2)) ;;
      --git-dir* | --work-tree* | --namespace*) return 0 ;;
      -*) j=$((j + 1)) ;;
      *) break ;;
    esac
  done
  [ "$j" -lt "$nt" ] && [ "${toks[j]}" = commit ] || return 0
  fraw="" mmsg="" mset=0 mknown=1 sflag=0 amend=0 reuse=0 trailers=""
  j=$((j + 1))
  while [ "$j" -lt "$nt" ]; do
    t="${toks[j]}"
    case "$t" in
      --) break ;;
      --file=*) fraw="${t#--file=}" ;;
      --file) j=$((j + 1)); fraw="${toks[j]:-}" ;;
      --message=*) addmsg "${t#--message=}" ;;
      --message) j=$((j + 1)); addmsg "${toks[j]:-}" ;;
      --signoff) sflag=1 ;;
      --no-signoff) sflag=0 ;;
      --amend) amend=1 ;;
      --trailer=*) trailers="$trailers${t#--trailer=}$nl" ;;
      --trailer) j=$((j + 1)); trailers="$trailers${toks[j]:-}$nl" ;;
      --reuse-message* | --reedit-message* | --fixup* | --squash*) reuse=1 ;;
      --*) ;;
      -?*)
        k=1
        while [ "$k" -lt "${#t}" ]; do
          ch="${t:k:1}"
          case "$ch" in
            s) sflag=1 ;;
            F | m | C | c | t)
              rest="${t:k+1}"
              if [ -z "$rest" ]; then
                j=$((j + 1))
                rest="${toks[j]:-}"
              fi
              case "$ch" in
                F) fraw="$rest" ;;
                m) addmsg "$rest" ;;
                C | c) reuse=1 ;;
              esac
              break
              ;;
            S | u) break ;;
          esac
          k=$((k + 1))
        done
        ;;
    esac
    j=$((j + 1))
  done
  raw="$cur ${cdirs[*]:-} $fraw"
  if [ -n "$loopvar" ] &&
    [[ $raw == *"\$$loopvar"* || $raw == *"\${$loopvar}"* ]]; then
    n=${#vnames[@]}
    for val in ${loopvals[@]+"${loopvals[@]}"}; do
      vnames[n]="$loopvar"
      vvals[n]="$val"
      check_one
    done
    unset "vnames[$n]" "vvals[$n]"
  else
    check_one
  fi
}

for seg in ${segments[@]+"${segments[@]}"}; do
  tokenize "$seg"
  nt=${#toks[@]}
  i=0
  while [ "$i" -lt "$nt" ]; do
    case "${toks[i]}" in
      do | then | else | elif | '!' | time) i=$((i + 1)) ;;
      *) break ;;
    esac
  done
  [ "$i" -lt "$nt" ] || continue
  case "${toks[i]}" in
    for)
      if [ $((i + 2)) -lt "$nt" ] && [ "${toks[i + 2]}" = in ]; then
        loopvar="${toks[i + 1]}"
        loopvals=("${toks[@]:i+3}")
      fi
      continue
      ;;
    done)
      loopvar=""
      loopvals=()
      continue
      ;;
    cd)
      if [ $((i + 1)) -lt "$nt" ]; then
        case "${toks[i + 1]}" in
          -) cur='$unknown' ;;
          /* | '~' | '~/'* | '$'*) cur="${toks[i + 1]}" ;;
          *) cur="$cur/${toks[i + 1]}" ;;
        esac
      else
        cur="$HOME"
      fi
      continue
      ;;
  esac
  while [ "$i" -lt "$nt" ] && [[ ${toks[i]} =~ ^([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]]; do
    setvar "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"
    i=$((i + 1))
  done
  [ "$i" -lt "$nt" ] || continue
  case "${toks[i]}" in
    git | */git) check_commit "$i" ;;
  esac
done

[ -n "$refusals" ] || exit 0
{
  echo "Refused by ~/.claude/hooks/commit-signoff.sh: a Signed-off-by trailer goes"
  echo "only into a repository whose contributing guide or CI asks for one:"
  echo
  printf '%s' "$refusals"
  echo
  echo "Where one is asked for, add Signed-off-by: <name> <address> to the"
  echo "message file as its last trailer, with the name and address that git"
  echo "config user.name and user.email give. Elsewhere take the trailer and"
  echo "any -s or --signoff out. Then commit again."
} >&2
exit 2
