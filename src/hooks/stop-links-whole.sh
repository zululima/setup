#!/usr/bin/env bash

# Claude Code Stop hook. When the turn's closing message gives a web link
# whose text is not its whole address, or names a pull request or issue by
# number, as PR 12, pull request 12, issue 12 or IS 12, with no /pull/12 or
# /issues/12 address in it, it sends the turn back once with each link and
# number to fix. Fenced blocks, code spans and images are skipped, and so are
# a source link whose text is its number, as [1], a draft's label such as
# Issue 1 title, and a link to another session, as [PR 12 merge](#local_x),
# whose text is that session's title. It also sends back a Slack web client
# address, app.slack.com/client/..., in a link or a fenced block, since it
# stays in the browser where a workspace address opens the Slack app. It backs
# the link rule under Prose in CLAUDE.md and step 4 of the slack-draft skill.

set -u

command -v jq >/dev/null 2>&1 || exit 0
input="$(cat 2>/dev/null)"
[ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)" = false ] || exit 0
last="$(printf '%s' "$input" | jq -r '.last_assistant_message // empty' 2>/dev/null)"
[ -n "$last" ] || exit 0

found="$(jq -rn --arg last "$last" '
  def prose:
    reduce split("\n")[] as $l ({out: [], fence: false};
      if ($l | test("^\\s*(```|~~~)")) then .fence = (.fence | not)
      elif .fence then .
      else .out += [$l] end)
    | .out | join("\n")
    | gsub("\\[[^\\[\\]\\n]*\\]\\(#local_[^()\\s]*\\)"; " ")
    | gsub("(?<!\\[)`[^`\\n]+`(?!\\])"; " ");
  ($last | prose) as $p
  | [$p | scan("(?<!!)\\[([^\\[\\]\\n]*)\\]\\((https?://(?:[^()\\s]|\\([^()\\s]*\\))+)\\)")
     | (.[0] | gsub("`"; "")) as $text | .[1] as $url
     | select($text != $url and ($text | test("^[0-9]+$") | not))
     | "- [\($text)](\($url)): make its text the address itself"]
    | unique as $links
  | [$p | scan("\\b(?:PRs?|[Pp]ull requests?|[Ii]ssues?|IS) #?[0-9]+(?:(?:,? and|,? or|,| ja| tai| &) #?[0-9]+)*(?![0-9]| (?:title|body)\\b)")
     | scan("[0-9]+")
     | select(. as $n | $p | test("/(pull|issues)/" + $n + "(?![0-9])") | not)]
    | unique
    | map("- PR or issue \(.): link it at its first mention, with the address gh pr view or gh issue view prints")
    | . as $numbers
  | [$last | gsub("(?<![`\\[])`[^`\\n]+`(?![`\\]])"; " ")
     | capture("https?://app\\.slack\\.com/client/[A-Z0-9]+/(?<c>[A-Z0-9]{8,})(?:/thread/[A-Z0-9]+-(?<s>[0-9]+)\\.(?<us>[0-9]+))?"; "g")
     | "- the Slack web client address of \(.c): give https://<workspace>.slack.com/archives/\(.c)"
       + (if .s then "/p\(.s)\(.us)?thread_ts=\(.s).\(.us)&cid=\(.c)" else "" end)
       + " instead, which opens the Slack app"]
    | unique as $slack
  | ($slack + $links + $numbers)[:12] | join("\n")
' 2>/dev/null)"
[ -n "$found" ] || exit 0

printf '%s\n%s\n%s\n' "This reply breaks the link rule under Prose in ~/.claude/CLAUDE.md: a web address the reader opens is a clickable link whose text is the whole address, as [https://example.com](https://example.com), and a pull request or issue the reply names is such a link at its first mention. In it, these break the rule:" "$found" "The user reads only the turn's last message, since the app folds away what stands above it, so write the closing message again in full, with each of these links as it should read and its closing question alone on the last line, without calling wrap_up again. A number that names no pull request or issue, such as a numbered finding, is reworded instead. A source link whose text is its number, as [1], stays." >&2
exit 2
