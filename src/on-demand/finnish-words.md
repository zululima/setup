---
trigger: prompt-words :: että|mutta|myös|tämä|tässä|tätä|tuo|tuon|tuosta|tuota|edelleen|koska|joka|jotka|kanssa|mitä|mikä|miksi|miten|missä|kuinka|vain|niin|jos|ovat|olla|olen|olet|voit|voisitko|voitko|kun|eikä|sekä|joten|jotta|teidän|sinun|mulle|sulle|mun|kiitos|siitä|niitä|onko|onks|ole|oli|ei|ja|tai|vai|eli|hei|moi|joo|vielä|pitää|pitäisi|tehdä|ihan|kaikki|jotain|.*(ä|ö|Ä|Ö).* :: 2
trigger: reply-words :: että|mutta|myös|tämä|tässä|tätä|tuo|tuon|koska|joka|jotka|kanssa|mitä|mikä|miksi|miten|missä|kuinka|vain|niin|jos|ovat|olla|olen|olet|voit|voisitko|voitko|kun|eikä|sekä|joten|jotta|teidän|sinun|mulle|sulle|mun|kiitos|siitä|niitä|onko|onks|ole|oli|ei|ja|tai|vai|eli|hei|moi|joo|vielä|pitää|pitäisi|tehdä|ihan|kaikki|jotain :: 5
trigger: tool :: ^Bash$ :: gh[[:space:]]+(pr|issue)[[:space:]]+(create|edit)[[:space:]].*(\\n|[^[:alpha:]])(että|mutta|myös|tämä|tässä|koska|jotka|ovat|eikä|sekä|joten|jotta|siitä|niitä|mitä|vielä|pitää)[^[:alpha:]]|(\\n|[^[:alpha:]])(että|mutta|myös|tämä|tässä|koska|jotka|ovat|eikä|sekä|joten|jotta|siitä|niitä|mitä|vielä|pitää)[^[:alpha:]].*gh[[:space:]]+(pr|issue)[[:space:]]+(create|edit)[[:space:]] :: block
trigger: tool :: ^(Write|Edit|Bash)$ :: (\\n|[^[:alpha:]])(että|mutta|myös|tämä|tässä|koska|jotka|ovat|eikä|sekä|joten|jotta|siitä|niitä|mitä|vielä|pitää)[^[:alpha:]].*(\\n|[^[:alpha:]])(että|mutta|myös|tämä|tässä|koska|jotka|ovat|eikä|sekä|joten|jotta|siitä|niitä|mitä|vielä|pitää)[^[:alpha:]] :: context
---

# Terms from English that take a Finnish word

These entries belong to the glossary in `~/.claude/on-demand/finnish-terms.md`, whose rules hold
for them. Its list "Keep the English word" stays there.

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
- cookie, of a website: eväste, as in "evästeen" and "evästeet". Not cookie, as in
  "Cookie-ilmoitus". Source: https://fi.wikipedia.org/wiki/Eväste, the article the English "HTTP
  cookie" links to; its first sentence gives keksi as a second name. Set by the dream's Finnish
  check, 2026-12-17.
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
- header, of a protocol message such as an HTTP request: otsake, as in "otsakkeen" and
  "Host-otsake". Not header, as in "-headerista". A header file of C code is not this term.
  Source: https://tieteentermipankki.fi/wiki/Tietojenkäsittelytiede:otsake, the entry of Tieteen
  termipankki for the English "header", a part of each level of a protocol stack; the Finnish
  Wikipedia's article HTTP writes "Host-otsake". Set by the dream's Finnish check, 2026-12-17.
- invest, invest in yourself: sijoittaa, as in "sijoitat itseesi". Not investoida. Set by the user,
  2026-11-19: "täälla sijoitat*", said about a stand slide that wrote "Täällä
  investoit itseesi".
- prompt, to an AI: kehote, as in "kehotteet" and "kehotteesi". Not prompti. Source:
  https://finto.fi/yso/fi/page/p40609, Finto's "kehotteet (tekoäly)" for the English "prompts
  (artificial intelligence)"; https://fi.wikipedia.org/wiki/Kehotesuunnittelu, the article the
  English "Prompt engineering" links to, uses the same word. The feedback on the prompt at the
  end of a Finnish reply, which a hook looks for by that word, says kehote, as in "Kehote
  oli selkeä". Set by the dream's Finnish check, 2026-11-10.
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
