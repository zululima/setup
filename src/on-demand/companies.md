---
trigger: prompt :: (^|[^[:alpha:]])(company|companies|startup|startups|founder|revenue|firma|firman|firmalla|osakeyhtiö|liikevaihto)([^[:alpha:]]|$)
trigger: tool :: ^WebSearch$ :: (^|[^[:alpha:]])(company|startup|founder|ceo|oy|firma|toimitusjohtaja)([^[:alpha:]]|$) :: context
trigger: reply :: (founder( and ceo)? of|(has|have|runs?|owns?|founded|started) (a|an|their own) ([[:alpha:]-]+ ){0,3}(company|startup|firm|business))([^[:alpha:]]|$)
---

# Companies a reply rests on

- Before a reply rests anything on a company, such as that a person runs one, what they know from
  it or what companies gain, the session reads its revenue, profit, staff and founding date, and the
  reply gives them beside its name. A title such as founder or CEO, the company's own site, a post
  or an affiliation in a paper shows that the company exists, never that it trades.
- A company with no accounts on file is called that, with its founding date, never a company without
  revenue. No point about what companies earn, gain or learn rests on it.
- A Finnish company's page at `https://tietopalvelu.ytj.fi`, found by its business id, gives its
  founding date and the registers it is in, such as the employer register. The Taloustiedot tab of
  its page at `https://www.asiakastieto.fi` gives revenue, profit and staff for the last five years.
  The business id stands at the foot of the company's own site, or
  `https://avoindata.prh.fi/opendata-ytj-api/v3/companies?name=<name>` gives it, among other
  companies whose names hold the same letters. Where curl in the sandbox refuses their certificates,
  Claude in Chrome reads them.
