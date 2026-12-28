---
trigger: prompt :: (^|[^[:alpha:]])(autolla|bussilla|junalla|kävellen|pyörällä|ajomatka[a-zäö]*|reitti|lähin|lähimpä[a-zäö]*|lähempänä|near me|nearby|by (car|bus|train|bike)|on foot|driv(e|ing) (to|there)|how (do|can) i get to|miten pääsen|kumpaan [^.?!]{1,40}mennä|mennä [^.?!]{1,60} vai )([^[:alpha:]]|$)
trigger: tool :: ^Bash$ :: routing\.openstreetmap|project-osrm|digitransit|nominatim :: context
---

# Where the user sets out from

The user, 2026-12-28: "pliis kato ens kerralla mun lokaatio", said after a reply compared the way to
two shops from both home and the office and then asked which of the two they would leave from.

Claude's reading:

- Before a reply that turns on where the user is, such as which shop is easier to reach, a travel
  time or the nearest place, the session reads where they are and answers from there alone. It
  neither asks nor lists several starting points.
- The Mac's router tells it: `netstat -rn -f inet | grep '^default'` prints its address, and
  `~/.claude/family-and-car.md`, a private file, says which router is the home's and which the
  office's. The Linux desktop stands at home.
- The router shows where the computer is, so the user's own words on where they are or leave from
  come first. On a router the file does not name, such as a phone's hotspot, the session goes by
  those words and the day's calendar, and asks only when neither tells.
- The reply says in a few words which place it counted from.
- The home address goes into no request to an outside service: a route is counted from a public
  place nearby, such as the area's station.
