---
trigger: tool :: ^Bash$ :: (^|[^[:alnum:]_-])jq[[:space:]] :: context
trigger: tool :: ^mcp__claude-in-chrome__javascript_tool$ :: [Tt]rash|[Dd]elete|[Rr]emove :: context
trigger: tool :: ^(Edit|Write)$ :: "file_path":"[^"]*\.json" :: context
trigger: tool :: ^WebSearch$ :: . :: context
trigger: tool :: ^Bash$ :: [.]claude/projects :: context
trigger: tool :: ^Bash$ :: [Ss][Qq][Ll]ite :: context
trigger: prompt :: why (does|do|is|are) [^.?!]{0,40}(say|show|less|more|different|off by)|(does|do) ?n.?t (match|add up)|miksi [^.?!]{0,40}(näyttää|sanoo|eri|vähemmän|enemmän)
---

# Checks that find nothing

- A check whose answer is that nothing matched, such as no overlap between two lists or no item
  missing, first shows that it read real values: it prints one row of each list it compared, or
  counts the empty values in them, before a reply or a step that changes data rests on it. jq gives
  `null` for a field that is not there, with no error, and a join on nulls matches nothing, so a
  misnamed field reads as a clean result.
- A list of items a bulk delete must skip, such as the shared photos a delete loop in a web page
  leaves alone, is such a check: before the delete starts, count the empty ids and labels in it, and
  test that each entry matches the item as the page the delete runs in shows it, since the same
  item can carry another id in another view.
- The list a user approves a bulk delete from groups the items as the app shows them, each folder or
  other group by its own name with what it holds under it, since the user may know the items by that
  name alone. A folder the delete would leave empty is on that list, or stays.
- A step that removes or changes many items, such as a bulk delete or move, is bracketed by counts
  it should leave as they are, such as each album's or folder's size, taken before and after it. A
  count that moved is put right before the reply, which names it.
- A key that an edit adds to a JSON file or renames there is first looked for in the whole file,
  since jq, like JavaScript's `JSON.parse`, keeps only the last of two same keys, with no error, so
  a check through jq shows the other one alone. After the edit, `grep -c` on the key in the raw text
  gives 1, and `jq -c --stream 'select(length == 2) | .[0]' <file> | sort | uniq -d` prints no
  path, which it would for a key held twice.
- A search whose answer is that something does not exist, such as a road open only to low-emission
  cars, is such a check: it runs on the user's own words as well as on the official term the
  session reads them as, and a reply that says no such thing exists names both searches. The prompt
  feedback renames a word of the user's only once a search shows that the new term covers what they
  meant.
- A count or a size of files that a price or another figure rests on takes each file once, by its
  real path, since a linked folder lists the same files again. `~/.claude/projects` holds such
  links, and `find -L ~/.claude/projects -maxdepth 2 -name '*.jsonl' -exec realpath {} + | sort -u`
  lists each session's transcript there once.
- A search for a text in a program's stored data, such as an extension's settings in a browser's
  SQLite file, decodes each value first, since the program may store the text as UTF-16, where a
  search for its plain bytes finds nothing. A reply calls the text missing only once the same search
  has found a text known to be in that value. A setting a reply has the user add, such as a filter
  for a site, is checked the same way against what would switch it off, such as the program's list
  of sites it skips.

# A figure another program shows

- A reply that explains how another program gets a figure, such as the rounding behind an app's
  total, first runs that rule on every day or item whose figure the session can read, at least five,
  and on the program's own list of the parts where it shows one. A rule that fits only the figure
  asked about, or misses one of the others, is not given as the reason: the reply says the reason is
  not found yet.
