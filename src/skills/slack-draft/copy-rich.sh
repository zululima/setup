#!/bin/sh
# Puts an HTML file on the macOS clipboard as HTML, RTF and plain text, then reads
# each back. Slack's message box keeps link text, bold, lists and code only from a
# rich paste, and a target that reads plain text alone still gets the words.
#
#   copy-rich.sh [--emoji] <file.html>
#
# Exits non-zero when a type is missing after the write. Exits 3 without copying
# when the text outside <code> and <pre> holds a :word:, which Slack shows as an
# emoji, unless --emoji says the draft means it. Exits 4 without copying when a
# link's text holds <code>, since Slack drops such a link from a paste.
set -eu

emoji=no
if [ "${1:-}" = --emoji ]; then
  emoji=yes
  shift
fi

html=${1:-}
if [ -z "$html" ] || [ ! -f "$html" ]; then
  echo "usage: copy-rich.sh [--emoji] <file.html>" >&2
  exit 2
fi

if [ "$emoji" = no ]; then
  codes=$(perl -0777 -ne 's{<(code|pre)\b[^>]*>.*?</\1>}{}gis; s{<[^>]*>}{}g;
    print "$1\n" while /(:[A-Za-z0-9_+-]+:)/g' "$html" | sort -u)
  if [ -n "$codes" ]; then
    echo "copy-rich.sh: Slack shows these as emoji, so reword them or pass --emoji:" >&2
    printf '%s\n' "$codes" >&2
    exit 3
  fi
fi

coded=$(perl -0777 -ne 'while (m{<a\b[^>]*>(.*?)</a>}gis) {
  my $t = $1; print "$t\n" if $t =~ /<code\b/i }' "$html")
if [ -n "$coded" ]; then
  echo "copy-rich.sh: Slack drops these links, so put each on plain words beside the code:" >&2
  printf '%s\n' "$coded" >&2
  exit 4
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Slack turns each line break between two tags into an empty line of the message.
perl -0777 -ne 'for (split m{(<pre\b[^>]*>.*?</pre>)}is) {
  unless (/^<pre\b/i) {
    s{[ \t\r\n]*(</?(?:meta|p|ul|ol|li|blockquote|br)\b[^>]*>)[ \t\r\n]*}{$1}gi;
    s/^[ \t\r\n]+|[ \t\r\n]+$//g;
    s/[ \t]*[\r\n][ \t\r\n]*/ /g;
  }
  print }' "$html" > "$tmp/draft.html"

textutil -convert rtf -inputencoding UTF-8 -output "$tmp/draft.rtf" "$tmp/draft.html"
textutil -convert txt -inputencoding UTF-8 -output "$tmp/draft.txt" "$tmp/draft.html"

osascript -l JavaScript - "$tmp/draft.html" "$tmp/draft.rtf" "$tmp/draft.txt" <<'EOF'
ObjC.import("AppKit");
function run(argv) {
  const pb = $.NSPasteboard.generalPasteboard;
  pb.clearContents;
  pb.setStringForType($.NSString.stringWithContentsOfFileEncodingError(argv[0], $.NSUTF8StringEncoding, null), "public.html");
  pb.setDataForType($.NSData.dataWithContentsOfFile(argv[1]), "public.rtf");
  pb.setStringForType($.NSString.stringWithContentsOfFileEncodingError(argv[2], $.NSUTF8StringEncoding, null), "public.utf8-plain-text");
  const html = ObjC.unwrap(pb.stringForType("public.html")) || "";
  const rtf = pb.dataForType("public.rtf");
  const text = ObjC.unwrap(pb.stringForType("public.utf8-plain-text")) || "";
  const links = (html.match(/<a\s/g) || []).length;
  if (!html || rtf.isNil() || !text) {
    throw new Error("clipboard is missing a type: html " + html.length + ", rtf " + (rtf.isNil() ? 0 : rtf.length) + ", text " + text.length);
  }
  return "clipboard: html " + html.length + " chars with " + links + " links, rtf " + rtf.length + " bytes, text " + text.length + " chars\n" + text.slice(0, 120);
}
EOF
