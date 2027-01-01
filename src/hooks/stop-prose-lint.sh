#!/usr/bin/env bash

# Claude Code Stop hook. When the turn's closing message, or the recap or
# question of its next-step box, breaks a Prose rule that a pattern can find, it
# sends the turn back once with those lines: a name followed by its company form
# Oy or Oyj on a line with no business ID, a dash, bullet, typographic quote or
# apostrophe, angle quote, arrow or ellipsis character, a reply that opens with
# a Finnish yes word such as joo, a pointer to an earlier reply or to text
# above, which the user does not read, or a step given with an if, such as "if
# you haven't yet", and, in a turn with no wrap_up call, a question on the last
# line over 100 characters, the most the next-step box's question holds, one
# that leaves the answer open, such as "What would you like to work on?", for
# which the app draws no button, or one whose yes the app takes for an action of
# its own, which it draws only when its state holds, so that Cmd+Enter would
# press nothing: a question that merges or opens a pull request with no sentence
# saying the app has no button for it, and one that asks to commit, or asks to
# put something in under a text that offers a commit, which no such sentence
# helps. Fenced blocks other than text blocks, code spans, URLs, quotes and
# block quotes are skipped, and the company form is let through in a text block
# and a table row too.

set -u

command -v jq >/dev/null 2>&1 || exit 0
input="$(cat 2>/dev/null)"
[ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)" = false ] || exit 0
last="$(printf '%s' "$input" | jq -r '.last_assistant_message // empty' 2>/dev/null)"
transcript="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)"
box=""
if [ -f "$transcript" ]; then
  box="$(tail -n 300 "$transcript" | jq -rs '
    (map(.type == "user" and .isMeta != true
         and ([.message.content | arrays | .[] | .type?] | index("tool_result") | not)) | rindex(true)) as $p
    | select($p != null) | .[$p:][] | select(.type == "assistant") | .message.content[]?
    | select(.type == "tool_use" and .name == "mcp__ccd_turn__wrap_up") | .input
    | (.recap // empty), (.ask // empty)
  ' 2>/dev/null)"
fi
[ -n "$last$box" ] || exit 0

hits="$(jq -rn --arg last "$last" --arg box "$box" '
  def lines($text):
    reduce split("\n")[] as $l ({out: [], fence: null};
      if .fence == null then
        if ($l | test("^\\s*```")) then .fence = ($l | test("^\\s*```text\\s*$"))
        else .out += [$l] end
      elif ($l | test("^\\s*```\\s*$")) then .fence = null
      elif .fence and $text then .out += [$l]
      else . end)
    | .out[] | select(test("^\\s*>") | not)
    | gsub("`[^`\\n]*`"; " ") | gsub("https?://[^\\s)\\]]+"; " ") | gsub("\"[^\"\\n]*\""; " ");
  ($last + "\n\n" + $box) as $all
  | [($all | lines(false) | select(test("^\\s*\\|") | not) | select(test("\\b\\d{7}-\\d\\b") | not)
      | select(test("(?<![\\p{L}\\p{N}])(?!(A|An|The|No|With|Without|Ilman|Ei)\\s)\\p{Lu}[^\\s,;:()]*\\s+Oyj?(?![\\p{L}\\p{N}-])"))
      | "company form: " + .),
     ($all | lines(true)
      | select(test("[\u2013\u2014\u2022\u2018\u2019\u201a\u201c\u201d\u201e\u2026\u2039\u203a\u00ab\u00bb\u2190-\u21ff\u27f5-\u27ff]"))
      | "character: " + .),
     ($last | select(test("^[\\s*_]*(kyllä|joo|juu)(?![\\p{L}\\p{N}])"; "i"))
      | "opener: " + (split("\n") | first)),
     ($all | lines(false)
      | select(test("\\b(are|is|stays?|stand|still|given) (in|from) my (previous|last|earlier|prior) (reply|message|answer)\\b|\\bfrom my (previous|last|earlier|prior) (reply|message|answer) (still )?(hold|stand|apply)|\\bsee my (previous|last|earlier|prior) (reply|message|answer)\\b|\\b(shown|sent) above\\b|\\b(on|ovat|löytyy|löytyvät|näkyy|näkyvät|kuten) (edellisess|aiemmass)ä (vastaukse|viesti)ss|\\b(edellisen|aiemman) (vastauksen|viestin) \\p{L}+ (pätevät|pysyvät|ovat yhä|ovat edelleen)"; "i"))
      | "pointer: " + .),
     ($last | lines(false)
      | select(test("^\\s*([-*+]\\s|\\d+[.)]\\s|#{1,6}\\s|\\*\\*)"))
      | select(test("(?<!\\p{L})(if you have(n\u0027t| not)(?!\\p{L})[^.;:?!]*(?<!\\p{L})(yet|already)|unless you((\u0027ve| have) already| already have)|jos et (ole(?!\\p{L})[^.;:?!]*(?<!\\p{L})(jo|vielä)|(jo|vielä) ole)|ellet (ole(?!\\p{L})[^.;:?!]*(?<!\\p{L})jo|jo ole))(?!\\p{L})"; "i"))
      | "step with an if: " + .),
     ($last | select($box == "") | [split("\n")[] | select(test("\\S"))] | last // ""
      | select(test("\\?[\\s*_]*$") and length > 100)
      | "box question of \(length) characters: " + .),
     ($last | select($box == "") | select(test("merge button|yhdistämispainik"; "i") | not)
      | [split("\n")[] | select(test("\\S"))] | last // ""
      | select(test("\\?[\\s*_]*$") and test("pull request|\\bPRs?\\b"; "i") and test("\\b(merge|squash)\\b|(?<!\\p{L})yhdistä(n|nkö|mmekö|ä)(?!\\p{L})"; "i"))
      | "merge question: " + .),
     ($last | select($box == "") | [split("\n")[] | select(test("\\S"))] | (.[:-1] | join("\n")) as $above | last // ""
      | select(test("\\?[\\s*_]*$"))
      | (gsub("`[^`\\n]*`"; " ") | gsub("\"[^\"\\n]*\""; " ")) as $ask
      | if ($ask | test("(?<!\\p{L})(I|we|to|and|or|then|now|also|just) commit(?!\\p{L}| message| [0-9a-f]{7})|(?<!\\p{L})commit (it|them|this|that|these|those|the)(?!\\p{L})|(?<!\\p{L})(teenkö|tehdäänkö|luonko)(?!\\p{L}).*(?<!\\p{L})commit|(?<!\\p{L})commit(oinko|oidaanko|taanko)"; "i"))
          or (($ask | test("(?<!\\p{L})(put|add|get|land|lisäänkö|vienkö|laitanko)(?!\\p{L})"; "i")) and ($above | test("(?<!\\p{L})(I|we)( can| could| will| would)? commit(?!\\p{L})|(?<!\\p{L})commit (it|them)(?!\\p{L})"; "i")))
        then "commit question: " + .
        elif ($ask | test("(?<!\\p{L})(open|create) (a|an|it|its|one|the)(?!\\p{L}).*(pull request|\\bPR)(?!\\p{L}|\\s*#?\\d)|(?<!\\p{L})(avaanko|luonko|teenkö)(?!\\p{L}).*(pull request|\\bPR)(?!\\s*#?\\d)"; "i"))
          and ($above | test("(?<!\\p{L})no (\\w+ )?button for|ei ole \\p{L}*painiketta"; "i") | not)
        then "pull request question: " + .
        else empty end),
     ($last | select($box == "") | [split("\n")[] | select(test("\\S"))] | last // ""
      | select(test("\\?[\\s*_]*$") and (test("(?<!\\p{L})(or|vai|tai)(?!\\p{L})"; "i") | not))
      | select(test("(^|[.,:;!] )[\\s*_]*((so|and|now),? )?(what (would you like|do you (want|need)|(shall|should|can|could|will|do|are) (we|I) )|what(\u0027s| is| comes)? next(?!\\p{L})|anything (else|you|I)(?!\\p{L})|how (can|may|could) I help|where (shall|should|do) (we|I) (start|begin)|mitä (haluat|haluaisit|tehdään|teemme|teen|voin|muuta|seuraavaksi)|miten voin auttaa|millä jatketaan)"; "i"))
      | "open question: " + .)]
  | map(sub(": \\s+"; ": ") | .[0:200]) | .[0:6] | map("  " + .) | join("\n")
' 2>/dev/null)"
[ -n "$hits" ] || exit 0

{
  echo "This reply breaks a Prose rule of ~/.claude/CLAUDE.md, or the box question rule of ~/.claude/on-demand/next-step-box.md, in:"
  printf '%s\n' "$hits"
  echo "That reply still stands in the chat right above this, so write none of it again. End this turn with only each line named here as it should read, under the words Corrected line, or Korjattu rivi in a Finnish reply, and then its closing question, alone on the last line, since the app draws its buttons from the turn's last message alone. A draft or a text to paste that holds such a line is written out whole. What a line should read: a company named without Oy, unless the form is what tells two entities apart or is a value to type in, which goes in a code span; a full stop, comma, colon or semicolon in place of a dash; - or * for a bullet; straight quotes and apostrophes; > or the word then in place of an arrow; three dots for an ellipsis; a question on the last line of at most 100 characters, its task and picks in their shortest full words, with what each costs in the options above it; right above a question that asks to merge a pull request, unless that one is approved with green checks, the sentence The app has no merge button for this pull request, so answer \"Yes, merge it\" or \"Not yet\"., without which Cmd+Enter presses nothing; right above one that asks to open a pull request, the sentence The app has no button for this pull request, so answer \"Yes, open it\" or \"Not yet\".; in place of a question that asks to commit, the commit made and pushed without asking, or, where a real choice is left, that choice in other words, such as Shall I put the row into pull request 12 from here?, with no text above it that offers a commit; in place of a question that leaves the answer open, for which the app draws no button, one that a yes or a pick answers, the pick of the session first, or, with nothing left to do or ask, its handoff.md written and then Shall I archive this session now that its handoff is written?; a Finnish answer that opens with the answer itself, never a yes word such as joo; a step with no if, its trace read in this turn, such as the sent message, the push or the file it leaves, and the step left out where that shows it done, or, where no tool can read its trace, such as a message in Signal, the step as it stands and a box question whether it is done, such as Did you send the three requests in Signal?; and whatever a pointer to an earlier reply or to text above stands for written out in this message. Only when the line is in the next-step box's recap or question, call wrap_up again first, with it fixed there, and then write the closing message whole after it, since the app can cut the text before that call to a summary."
} >&2
exit 2
