#!/usr/bin/env bash

# transcript-lines.sh <transcript> [<text>...]: prints the lines of a session's
# transcript that a hook looks at. With no text, those are what Claude and the
# user wrote, without tool results and the app's own records. With one or more
# texts, every line that holds one of them, each taken literally.
#
# Not a hook itself. The hooks that read a transcript take its lines from here,
# since a long session's passes 100 MB, jq and the grep of macOS need seconds
# for that much, and Claude Code cancels a hook at its time limit without a
# word. perl reads the same file in a fraction of a second.

set -u
[ -f "${1:-}" ] || exit 0
LC_ALL=C exec perl -e '
  my ($file, @texts) = @ARGV;
  open my $in, "<", $file or exit 0;
  while (my $line = <$in>) {
    if (@texts) {
      for (@texts) { if (index($line, $_) >= 0) { print $line; last } }
    } else {
      print $line if index($line, q("type":"assistant")) >= 0
        || index($line, q("type":"user")) >= 0 && index($line, q("type":"tool_result")) < 0;
    }
  }' "$@"
