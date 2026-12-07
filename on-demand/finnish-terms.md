---
trigger: prompt-words :: että|mutta|myös|tämä|tässä|tätä|tuo|tuon|koska|joka|jotka|kanssa|mitä|mikä|miksi|miten|missä|kuinka|vain|niin|jos|ovat|olla|olen|olet|voit|voisitko|voitko|kun|eikä|sekä|joten|jotta|teidän|sinun|mulle|sulle|mun|kiitos|siitä|niitä|onko|onks|ole|oli|ei|ja|tai|vai|eli|hei|moi|joo|vielä|pitää|pitäisi|tehdä|ihan|kaikki|jotain|.*(ä|ö|Ä|Ö).* :: 2
trigger: reply-words :: että|mutta|myös|tämä|tässä|tätä|tuo|tuon|koska|joka|jotka|kanssa|mitä|mikä|miksi|miten|missä|kuinka|vain|niin|jos|ovat|olla|olen|olet|voit|voisitko|voitko|kun|eikä|sekä|joten|jotta|teidän|sinun|mulle|sulle|mun|kiitos|siitä|niitä|onko|onks|ole|oli|ei|ja|tai|vai|eli|hei|moi|joo|vielä|pitää|pitäisi|tehdä|ihan|kaikki|jotain|.*(ä|ö|Ä|Ö).* :: 8
---

# Finnish words for terms from English

The user, 2026-11-10: "maybe we should start building a finnish dictionary locally since things
like murupolku is linkkipolku in wikipedia. maybe add that to dreaming so that it would find any
proper use cases of a finnishisezed word or a wikipedia rticle etc. we would use that. otherwise we
would use the the english word like breadcrumbs. i should be able to tell on sesions too that a
word doesnt really exist in finnish and should be used the english oen".

Claude's reading of those words, for every Finnish text a session writes, such as a draft, a review
page, an interface string, meeting minutes or a reply:

- A term listed below takes the word its entry gives, inflected as Finnish inflects it.
- Minutes that retell a speaker use the entries too, as in katselmoi for a speaker's reviewaa: the
  speaker's own word stays only in the transcript's lines and in quotation marks.
- A term from English that is not listed keeps its English word, inflected the Finnish way, as in
  "placeholderin". A session translates none itself and picks no Finnish word because it has met it
  somewhere: murupolku is in use too, and the entry still says linkkipolku. An everyday Finnish word
  that a general dictionary has, such as tiedosto, painike or selain, is no such term and needs no
  entry.
- When the user says in a session that a Finnish word does not exist or is wrong, or names the word
  to use, the session writes or rewrites the entry in the same turn without asking, with their words
  and the date, and redoes its text under it. An entry the user set changes only on the user's
  words: no session and no dream run rewrites or removes it.
- The `finnish` source of the dream workflow, `~/.claude/workflows/dream.js`, reads what sessions
  wrote in Finnish since its last run, looks up each term that has no entry and proposes entries,
  which the dream review adds without a question and lists. A term goes under the first heading
  when the Finnish Wikipedia titles its article on the thing with a Finnish word or a term bank
  lists one, and under the second when neither does. A word that only translated software uses is
  not enough: that is where paikkamerkki comes from. Those entries are wanted in this
  file, one bullet each.
- Entries stand A to Z by the English term, one bullet each: the English term, the word to use, the
  words not to use, the source, and who set it and when.

## Use the Finnish word

- breadcrumb, breadcrumbs, breadcrumb trail: linkkipolku. Not murupolku. Source:
  https://fi.wikipedia.org/wiki/Linkkipolku, the article the English "Breadcrumb navigation" links
  to; its first sentence gives murupolku as a second name, and the Finnish Wikipedia has no page
  Murupolku. Set by the user, 2026-11-10: "murupolku is linkkipolku in wikipedia".
- client, of an app: asiakasohjelma. Not client. Set by the user, 2026-11-09: "client =
  asiakasohjelma", said about a Finnish review page that wrote "client". A command, a path or quoted
  output keeps client, which is Claude's reading.
- code review, review of a pull request: katselmointi, with the verb katselmoida. Not review,
  reviewata or reviewaaminen. Source: https://fi.wikipedia.org/wiki/Koodin_katselmointi, the article
  the English "Code review" links to. Set by the dream's Finnish check, 2026-11-10.
- done, of a step ticked on a checklist: valmis, as in "3 / 8 valmis" and "valmis ja seuraava". Not
  tehty. Set by the user, 2026-12-01: "also its probably valmis and not tehty", said about the key
  hints of a PR's review page.
- down payment, the buyer's own share of a home's price: omarahoitusosuus, or omat säästöt in plain
  text. Not käsiraha, which is the deposit given with a purchase offer, counted into the price when
  the deal goes through and kept by the seller, up to 4 % of the price, when the buyer backs out.
  Sources: https://www.finanssivalvonta.fi/kuluttajalle/lainat/asuntolainat-ja-lainakatto/ (updated
  25.6.2026) and https://www.finlex.fi/fi/lainsaadanto/1994/843, chapter 3, sections 3 and 6. Set by
  Claude's own correction, 2026-12-04, after the user asked "mikä on käsiraha?" about a Signal draft
  that used it for the 10 % down payment.
- drop-down list, drop-down menu, dropdown: alasvetovalikko. Not pudotusvalikko. Source:
  https://tieteentermipankki.fi/wiki/Tietojenkäsittelytiede:alasvetovalikko, the entry of Tieteen
  termipankki for the English "drop-down menu"; the English Wikipedia's "Drop-down list" links to no
  Finnish article. Set by the dream's Finnish check, 2026-11-10.
- inbox relay, inbox relays, in Nostr: saapuvien viestien rele, saapuvien viestien releet, where
  only rele inflects, as in "saapuvien viestien releen". Not inbox-rele. Set by the user, 2026-11-17:
  "T25: alt", which picked the Alternative "saapuvien viestien releet" on the White Noise review
  page over the proposal "inbox-releet".
- invest, invest in yourself: sijoittaa, as in "sijoitat itseesi". Not investoida. Set by the user,
  2026-11-19: "täälla sijoitat*", said about a stand slide that wrote "Täällä
  investoit itseesi".
- key package, in MLS: avainpaketti, as in "avainpaketin" and "avainpaketit". Not key package or
  keskusteluavain. Set by the user, 2026-11-17: "T26: avainpaketti", on the White Noise review page,
  whose proposal kept "key package".
- marmot, the animal in the names of White Noise's marmot emoji: murmeli, as in "Peukuttava
  murmeli" and "Murmeli ja sydän". Not marmot. Set by the user, 2026-11-19: "leave the murmeli
  hymiöt", after the second Finnish reviewer asked whether murmeli suits the emoji better. The
  protocol stays Marmot, as its entry under the second heading says.
- prompt, to an AI: kehote, as in "kehotteet" and "kehotteesi". Not prompti. Source:
  https://finto.fi/yso/fi/page/p40609, Finto's "kehotteet (tekoäly)" for the English "prompts
  (artificial intelligence)"; https://fi.wikipedia.org/wiki/Kehotesuunnittelu, the article the
  English "Prompt engineering" links to, uses the same word. The reply heading Prompt feedback,
  which a hook looks for, stays as it is, and the Finnish text under it says kehote, as in "Kehote
  oli selkeä". Set by the dream's Finnish check, 2026-11-10.
- relay, in Nostr: rele, as in "releet" and "Nostr-releiden". Set by the user, 2026-10-25.
- smart folder: älykäs kansio, as in "älykkäät kansiot". Not älykansio. Source: the Finnish macOS
  27 interface, which the White Noise review page quoted. Set by the user, 2026-11-17: "T70: älykäs
  kansio", replacing the proposal "älykansio".
- stack, the containers a project runs locally: stäkki, as in "stäkin", and a running one is
  "käynnissä", as in "kun stäkki on käynnissä". Not pino, not "ylhäällä" for up and not
  "pyörimässä". Set by the user, 2026-11-13: "kun stäkki on käynnissä", with "huonoa suomea", said
  about the review page of a work project's PR, which wrote "Kun stäkki on pyörimässä". That
  "pyörimässä" is out too is Claude's reading: the same day's earlier words, "kun stäkki on
  pyörimässä parempi suomennos", said about "Kun pino on ylhäällä", had been read as asking for it.
- tooltip: työkaluvihje. Not vihjeteksti. Source: https://fi.wikipedia.org/wiki/Työkaluvihje, the
  article the English "Tooltip" links to. Set by the dream's Finnish check, 2026-11-10.

## Keep the English word

- backend, back end: backend, inflected as "backendin". Not taustajärjestelmä, which Finto lists
  (https://finto.fi/oma/fi/page/p1458) and no Finnish Wikipedia article is titled. Set by the user,
  2026-11-10: "Yes, keep English", answering whether backend and frontend are listed as English
  words in place of taustajärjestelmä and edustajärjestelmä.
- frontend, front end: frontend, inflected as "frontendin". Not edustajärjestelmä, which Finto
  lists (https://finto.fi/oma/fi/page/p1457) and no Finnish Wikipedia article is titled. Set by the
  user, 2026-11-10, in the same answer as backend.
- hook, in software: hook, inflected as "hookit" and "hookin". Not koukku. No source shows a Finnish
  word: the English Wikipedia's "Hooking" links to no Finnish article, Finto lists koukut only as
  the object, and Tieteen termipankki has no entry. Set by the dream's Finnish check, 2026-11-10.
- Marmot, the messaging protocol: Marmot, as in "Marmot-protokolla". Not Murmeli. Set by the
  White Noise maintainers on PR 1032, 2026-11-17: "we don't want to translate the app name to each
  language. Or anything else that is a name", and the second Finnish reviewer, 2026-11-19:
  "Murmeli protokollan nimenä ei toimi, mutta ehkä hymiöissä". The marmot emoji are the entry
  marmot under the first heading.
- placeholder, of a field: placeholder, inflected as "placeholderin". Not paikkamerkki or
  paikkamerkkiteksti. Set by the user, 2026-11-10: "paikkamerkki ei ole oikea suomennos. placeholder
  siihen", said about the Finnish review page of a work project's PR.
- spinner, the loading indicator: spinner, inflected as "spinnerin". Not latausilmaisin. No source
  shows a Finnish word: the English Wikipedia's "Throbber" links to no Finnish article, and Finto
  and Tieteen termipankki list neither word. Set by the dream's Finnish check, 2026-11-10.
- White Noise, the messaging app: White Noise, inflected as "White Noisen", "White Noisea",
  "White Noiseen" and "White Noisessa", and "White Noise -sovellus" in a compound. Not Kohina.
  Source for the forms: https://kielitoimistonohjepankki.fi/ohje/nimien-taivutus-vieraskieliset-nimet/
  ("Baltimore : Baltimoren : Baltimorea : Baltimoreen", updated 16.9.2026). Set by the user,
  2026-11-18: "no kohina but white noise instead", reversing "T6: Kohina" of 2026-11-17.
