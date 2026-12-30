---
trigger: prompt-words :: että|mutta|myös|tämä|tässä|tätä|tuo|tuon|tuosta|tuota|edelleen|koska|joka|jotka|kanssa|mitä|mikä|miksi|miten|missä|kuinka|vain|niin|jos|ovat|olla|olen|olet|voit|voisitko|voitko|kun|eikä|sekä|joten|jotta|teidän|sinun|mulle|sulle|mun|kiitos|siitä|niitä|onko|onks|ole|oli|ei|ja|tai|vai|eli|hei|moi|joo|vielä|pitää|pitäisi|tehdä|ihan|kaikki|jotain|.*(ä|ö|Ä|Ö).* :: 2
trigger: reply-words :: että|mutta|myös|tämä|tässä|tätä|tuo|tuon|koska|joka|jotka|kanssa|mitä|mikä|miksi|miten|missä|kuinka|vain|niin|jos|ovat|olla|olen|olet|voit|voisitko|voitko|kun|eikä|sekä|joten|jotta|teidän|sinun|mulle|sulle|mun|kiitos|siitä|niitä|onko|onks|ole|oli|ei|ja|tai|vai|eli|hei|moi|joo|vielä|pitää|pitäisi|tehdä|ihan|kaikki|jotain :: 5
trigger: tool :: ^Bash$ :: gh[[:space:]]+(pr|issue)[[:space:]]+(create|edit)[[:space:]].*(\\n|[^[:alpha:]])(että|mutta|myös|tämä|tässä|koska|jotka|ovat|eikä|sekä|joten|jotta|siitä|niitä|mitä|vielä|pitää)[^[:alpha:]]|(\\n|[^[:alpha:]])(että|mutta|myös|tämä|tässä|koska|jotka|ovat|eikä|sekä|joten|jotta|siitä|niitä|mitä|vielä|pitää)[^[:alpha:]].*gh[[:space:]]+(pr|issue)[[:space:]]+(create|edit)[[:space:]] :: block
trigger: tool :: ^(Write|Edit|Bash)$ :: (\\n|[^[:alpha:]])(että|mutta|myös|tämä|tässä|koska|jotka|ovat|eikä|sekä|joten|jotta|siitä|niitä|mitä|vielä|pitää)[^[:alpha:]].*(\\n|[^[:alpha:]])(että|mutta|myös|tämä|tässä|koska|jotka|ovat|eikä|sekä|joten|jotta|siitä|niitä|mitä|vielä|pitää)[^[:alpha:]] :: context
---

# Finnish words for terms from English

The user, 2026-11-10: "maybe we should start building a finnish dictionary locally since things
like murupolku is linkkipolku in wikipedia. maybe add that to dreaming so that it would find any
proper use cases of a finnishisezed word or a wikipedia rticle etc. we would use that. otherwise we
would use the the english word like breadcrumbs. i should be able to tell on sesions too that a
word doesnt really exist in finnish and should be used the english oen".

Claude's reading of those words, for every Finnish text a session writes, such as a draft, a review
page, an interface string, meeting minutes or a reply:

- A term listed below or under "Use the Finnish word" in `~/.claude/on-demand/finnish-words.md`
  takes the word its entry gives, inflected as Finnish inflects it.
- Minutes that retell a speaker use the entries too, as in katselmoi for a speaker's reviewaa: the
  speaker's own word stays only in the transcript's lines and in quotation marks.
- A term from English that is not listed keeps its English word, inflected the Finnish way, as in
  "placeholderin". A session translates none itself and picks no Finnish word because it has met it
  somewhere: murupolku is in use too, and the entry still says linkkipolku. An everyday Finnish word
  that a general dictionary has, such as tiedosto, painike or selain, is no such term and needs no
  entry.
- A Finnish text that a tool call publishes, such as a pull request title or body that `gh` sends,
  is checked against these entries in the message before that call, each word rendered from an
  English term named there: the check at the turn's end comes after the text is already out.
- When the user says in a session that a Finnish word does not exist or is wrong, or names the word
  to use, the session writes or rewrites the entry in the same turn without asking, with their words
  and the date, and redoes its text under it. An entry the user set changes only on the user's
  words: no session and no dream run rewrites or removes it.
- The `finnish` source of the dream workflow, `~/.claude/workflows/dream.js`, reads what sessions
  wrote in Finnish since its last run, looks up each term that has no entry and proposes entries,
  which the dream review adds without a question and lists. A term goes under "Use the Finnish
  word" in `finnish-words.md` when the Finnish Wikipedia titles its article on the thing with a
  Finnish word or a term bank lists one, and under "Keep the English word" below when neither does.
  A word that only translated software uses is not enough: that is where paikkamerkki comes from.
  Those entries are wanted in the two files, one bullet each.
- Entries stand A to Z by the English term, one bullet each: the English term, the word to use, the
  words not to use, the source, and who set it and when.
- Entries for Nostr, MLS and the White Noise app stand under the same two headings in
  `~/.claude/on-demand/finnish-terms-nostr.md`, and a new one of that kind goes there.

## Keep the English word

- backend, back end: backend, inflected as "backendin". Not taustajärjestelmä, which Finto lists
  (https://finto.fi/oma/fi/page/p1458) and no Finnish Wikipedia article is titled. Set by the user,
  2026-11-10: "Yes, keep English", answering whether backend and frontend are listed as English
  words in place of taustajärjestelmä and edustajärjestelmä.
- commit, in version control: commit, inflected as "commitin" and "commitit". No source shows a
  Finnish word: the English Wikipedia's "Commit (version control)" links to no Finnish article, and
  Finto and Tieteen termipankki have no entry. Set by the dream's Finnish check, 2026-12-17.
- frontend, front end: frontend, inflected as "frontendin". Not edustajärjestelmä, which Finto
  lists (https://finto.fi/oma/fi/page/p1457) and no Finnish Wikipedia article is titled. Set by the
  user, 2026-11-10, in the same answer as backend.
- hook, in software: hook, inflected as "hookit" and "hookin". Not koukku. No source shows a Finnish
  word: the English Wikipedia's "Hooking" links to no Finnish article, Finto lists koukut only as
  the object, and Tieteen termipankki has no entry. Set by the dream's Finnish check, 2026-11-10.
- infrastructure as code: infra as code, inflected as "infra as codeksi", as in "AWS-ympäristö
  viedään infra as codeksi". Not "ympäristö kuvattuna koodina" or "kuvataan koodina". Set by the
  user, 2026-12-18: "tarkastappa nuo slidet siellä sanotaan ympäristö kuvattuna koodina, joka on
  varmaan infra as code. korjataa ai artifaktit", said about the slides of a sales offer.
- issue, in an issue tracker such as GitHub's: issue, inflected as "issuen" and "issuet". Not
  numero or julkaisuerä, which Finto and Tieteen termipankki give only for an issue of a periodical
  or a publication. No Finnish Wikipedia article is titled for it: the English "Issue tracking
  system" leads to "Support ticket", which links to no Finnish article. Set by the dream's Finnish
  check, 2026-12-17.
- placeholder, of a field: placeholder, inflected as "placeholderin". Not paikkamerkki or
  paikkamerkkiteksti. Set by the user, 2026-11-10: "paikkamerkki ei ole oikea suomennos. placeholder
  siihen", said about the Finnish review page of a work project's PR.
- pull request: pull request, inflected as "pull requestin". Not liitospyyntö or vetopyyntö, which
  the Finnish Wikipedia's articles Koodin katselmointi and Asahi Linux write in passing, while no
  article is titled with a Finnish word and Finto and Tieteen termipankki have no entry: the English
  "Pull request" leads to a section of "Distributed version control". Set by the dream's Finnish
  check, 2026-12-17.
- skill, of Claude Code and other agents: skill, as in "skillin" and "skillissä". Not the Finnish
  word for a person's skill, which Finto lists and a session wrote for an agent's skill on
  2026-12-17. Tieteen termipankki has no entry. Set by the dream's Finnish check, 2026-12-17.
- spinner, the loading indicator: spinner, inflected as "spinnerin". Not latausilmaisin. No source
  shows a Finnish word: the English Wikipedia's "Throbber" links to no Finnish article, and Finto
  and Tieteen termipankki list neither word. Set by the dream's Finnish check, 2026-11-10.
- staging, the environment a release is tried in before production: staging, inflected as
  "stagingin" and "stagingiin", as the user writes it: "koska stagingiin en pääse" [2026-10-26].
  Not näyttämöllepano, which Tieteen termipankki gives in the performing arts. Finto has staging
  only for the staging of cancer and a staging race in sport, and the English "Deployment
  environment" links to no Finnish article. Set by the dream's Finnish check, 2026-12-17.

## Finnish prompts

- A bare number beside a word for a day, as in "lomapäiville niiku 25 tms", is tried as a date
  first, here the 25th, and as an amount only when no date fits. When both fit, the reply gives both
  readings and answers the date one first. A figure found elsewhere that equals the number, such as
  a total of 25 hours in a time log, does not settle which one is meant.
- Lomapäivä in the user's prompts covers a public holiday, such as joulupäivä, as well as a day of
  annual leave.

## Finnish replies

- A Finnish reply to a yes-or-no question opens with the answer itself, as in "luku laski, koska
  ...", never with "joo" or "kyllä" in front of it.
