---
trigger: tool :: ^Bash$ :: (^|[^[:alnum:]_-])jq[[:space:]] :: context
---

# Checks that find nothing

- A check whose answer is that nothing matched, such as no overlap between two lists or no item
  missing, first shows that it read real values: it prints one row of each list it compared, or
  counts the empty values in them, before a reply or a step that changes data rests on it. jq gives
  `null` for a field that is not there, with no error, and a join on nulls matches nothing, so a
  misnamed field reads as a clean result.
- A step that removes or changes many items, such as a bulk delete or move, is bracketed by counts
  it should leave as they are, such as each album's or folder's size, taken before and after it. A
  count that moved is put right before the reply, which names it.
