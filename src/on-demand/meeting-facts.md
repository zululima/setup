---
trigger: prompt :: (^|[^[:alpha:]])(meetings?|palaver[a-zäö]*|kokou[a-zäö]*|pöytäkirj[a-zäö]*|muistio[a-zäö]*|litteroi[a-zäö]*)([^[:alpha:]]|$)|(the|meeting) minutes([^[:alpha:]]|$)|minutes (of|from) (the|our|a|last|yesterday|today)
trigger: tool :: ^(Read|Grep|Bash)$ :: /meetings/|/Litteroi/|pöytäkirj|(meeting[-_ ]?|/)minutes[^/"[:space:]]*\.(md|txt|pdf|docx) :: context
---

# Facts from a meeting

- Before a reply, advice or a question to someone rests on a fact from meeting minutes or a summary,
  the session checks it against the transcript or recording. It is called unconfirmed when the
  transcript does not show it.
