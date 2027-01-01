---
name: shopping
description: Finding, comparing and buying products and parts in Finland: reviews and service rates on verkkokauppa.com, Finnish specialist shops, independent tests, and parts that fit what the user owns. Load before searching for, comparing or recommending a product, shop or part.
---

# Products, shops and parts

- A product search on a shop with reviews, such as verkkokauppa.com, leads with the reviews: every
  product listed shows its review average and its number of reviews, and the ranking weighs both
  before price. A product with no reviews is called that, never left blank.
- A comparison lists every candidate the search found that meets the need and has 10 or more
  reviews, not only the ones the session favours. A pick with fewer reviews than a rival with a
  similar average says in the reply why it still wins, and a rival left out is named with the
  reason. Where the shop shows how the stars spread, the reply gives the number of 1 to 3 star
  reviews beside the average, and reads what those reviews complain about before it calls a
  product reliable.
- A pick weighs the shop's service and return rates where the shop publishes them, and gives each
  beside its product. Colours or variants of one model can show different rates, and a rate from
  few sales is named as that.
- A search for where to buy something in Finland checks the Finnish specialist shops for that kind
  of product, not only electronics chains and Hintaopas: search in Finnish by the trade's own
  product name, such as NFC-tunniste, accept a variant that does the job, such as NTAG216 for
  NTAG215, and name every shop checked before saying no Finnish shop has it.
- A shop or site the user names for buying something, which no search finds as a company, may be a
  page's title or a dealer's service, such as a brand dealer's parts page titled after the brand's
  parts. Before a reply says no such shop exists, the session searches the name as a phrase and on
  the sites of the brand's importer and dealers, and a page that carries the name is the one the
  user meant.
- A part for the user's car or a device fits by its attachment type: match the attachment the
  user's photos or vehicle data show against the maker's fitment data or a shop's attachment
  field, such as Motonet's Koukkukiinnitys, never against a line such as fits most arms, and name
  the attachment beside each part.
- A part for something the user owns matches all its fit turns on, such as a wiper blade's arm
  attachment and length, read from that product's own page, and the factory part from the maker's
  catalogue for its model code or VIN.
- A pick or comparison of products reads the independent tests of them, such as a consumer
  organisation's crash test of a child seat or a lab's review, and gives each result beside its
  product.
- A reply that answers whether a product is the best, or calls it less than the best, names each
  product that beats it, the spec it beats it on, read from that maker's own page, and its price,
  and says whether that spec matters for the user's use, such as a finer sound tuning for a car
  that keeps its factory speakers. A claim the reply cannot back that way stays out of it.
- A pick or comparison for a need, such as an amount of memory, looks on purpose for a cheaper way
  to the same need before a reply names the cheapest or the better buy: rank every configuration
  of each candidate by price per unit of the need, such as euros per GB of memory, price more
  units of a smaller model, the previous generation and refurbished, outlet and used offers, such
  as verkkokauppa.com's outlet and Tori.fi, and name each of these the reply did not price.
- Storage picked to keep files, such as the drive for a photo backup, is a hard drive or an SSD,
  never a USB stick, also as the cheaper option: "those things break. hdds dont really break"
  [2026-12-28]. Hard drives fail too, so the pick comes with a second copy somewhere else. Files that
  belong to someone else, such as a relative's photos, stay on that person's own devices and
  accounts, the second copy included, never in the user's: "in my proton drive? its not my photos"
  [2026-12-29].
- A comparison of memory tiers for local models puts each model in the smallest tier that one of
  its copies fits, the quantized copies others publish on Hugging Face included, found by searching
  the model's name there, not only its maker's own files. A step up that a reply says buys nothing
  names each model or bigger copy it does add, with its score.
- A price, a condition on it, such as a discount code or a payment method, or a delivery claim that
  a subagent or a price comparison site gives for a shop is read on the shop's own page, in Claude
  in Chrome when curl is blocked, before a reply repeats it, and one the shop's page could not
  confirm is called not confirmed beside it.
- A page with no crossed-out price is no proof that a shop has no sale, since a lasting price drop
  shows none. Before a reply says that a shop has no sale, or that a sale the user saw was somewhere
  else, the session reads the shop's running ads in Meta's ad library at
  `https://www.facebook.com/ads/library/`, with their start dates and the page they lead to, and an
  archived copy of the product page from before them. The reply then says whether the drop is
  already in today's price.
- A comparison and the buttons that pick from it price every offer as the user would get it: with
  the cheapest delivery the shop's own page offers to the user's area, or a free pickup at a store
  near them that the page shows holding the product, and the reply names which one each price
  includes. Each price also holds every fee the shop adds on the way to payment, such as Back
  Market's laadunvarmistusmaksu, read from the shop's cart summary with the item in it, and the
  offer the reply leads with is put in a cart and read there before the reply. A price from a shop
  whose cart the session did not read is called not checked for fees. A size given as one figure,
  such as 240 cm, is read as width or length from the product page or the maker's own range before
  a reply rests on it, and one no page settles is called not confirmed.
- A price for something the user buys is what a consumer in Finland pays: a seller's price before
  tax gets the VAT rate on Vero's current page, its fees in the base.
- A variant offered in place of the product picked, such as a special edition, another colour, a
  bundle or a used item, is compared with the pick line by line on both product pages: the maker's
  part code, the box contents and each spec the pick rested on, such as the receiver, the polling
  rate or a setup tool's support for its device id. Where the part codes differ, the maker's own
  page for the variant is read too, and no reply calls the two the same before that.
- A book is picked by its edition: where a shop lists a title more than once, the session reads each
  one's own page for its subtitle, page count and weight, and what the publisher says sets them
  apart, before a reply prices it. The reply names the edition it prices and what a cheaper one
  gives up, such as readable type in a pulp edition. A book its publisher has sold out is looked for
  used, on AbeBooks and eBay with delivery to Finland and import fees, before a reply calls it sold
  out.
- A list of things to buy, such as the parts of a build, first checks which of them the user
  already owns: the devices in the user's background file, their orders at the shops they use and
  the order confirmations in every mailbox they use. An item found there is listed as owned with
  its source in place of a purchase, and each source the session could not read is named.
- A purchase waits until it is known that what the person already has falls short, such as the free
  space on their laptop: "wait what why a new hard drive. we can just check how much space [they
  have] on their laptop" [2026-12-29]. Until then the step is that check, and no reply lists the
  purchase as a step or asks about it in its next-step box. A reason to buy that the check leaves
  standing, such as a second copy, is one line that says what goes wrong without it.
- Before a shopping list or a pick goes out, each spec on it is read against what the user's prompts
  and the session's earlier replies said about the need, such as an ingredient named as a likely
  cause of a reaction. A spec that raises what an earlier reply warned of is changed, or the reply
  names the conflict beside the item with the reason it still stands.
- A list that holds raw materials to mix or put together opens with what the result is to be, such
  as its ratio, and marks each material whose own figure differs from it as a raw material, with
  what it becomes, so none reads as the product to buy.
- A pickup point, parcel locker or store that an order goes to is the one nearest the delivery
  address among all that the shop and its carriers offer, never the one a checkout picks by itself.
  A point that `~/.claude/family-and-car.md` names for that address comes first. Otherwise the
  session compares the walking distance of every point offered before it picks, names the point
  picked and its distance in the reply, and adds it to that file for the next order.
- An order the user is to place at a shop that Claude in Chrome reaches is filled by the session:
  it puts each item in the cart there and picks the pickup point as the bullet above says, and the
  user's step is only what the session may not do, such as the sign-in and the payment, never a
  list of product links to order from. The reply names the tab and the cart's total, and gives the
  delivery address whole as the checkout shows it, the recipient first.
- Before a session fills a delivery address, it reads what `~/.claude/family-and-car.md` and
  `~/.claude/about-me/forms.md` say about that address, such as whose name goes first and the
  building and floor. When the recipient differs from the payer, it goes in the shop's separate
  delivery address, and the payer's details stay as they are. After each change to the cart or an
  address, the session reads the checkout again from top to bottom, since the shop can reset the
  delivery, the address, the payment method and the marketing boxes.

## Verkkokauppa.com

- In Claude in Chrome, `attributes.rating` in the site's own product-search response holds
  `averageOverallRating` and `reviewCount`. A search's result cards, the `article` elements of the
  page, give the same figures as "Arvosana 4.8/5 perustuen 15 arvosteluun". A search with
  `filter%5Bcategory%5D=<id>`, such as `gaming_mice`, keeps to one category, and a query matches
  the product names, so a brand whose names lack the query's words needs a search of its own.
- A product page's state JSON, fetched with curl, holds the price, the warranty in months and,
  under `detailsByPid`, `returns` and `service`, each with a `percentage`. The page shows them
  under "Huolto ja palautukset" as Palautukset and Huollot, and shows none where they are `null`.
- `/fi/product/<id>/x/reviews` holds the star spread in its `state` JSON as `ratingDistribution`,
  and the texts of the first reviews only. More of them are on the page that the link "Lue kaikki
  ... tuotearvostelua" opens, `/fi/product/<id>/<slug>/reviews`, read in the browser. A
  review whose `productId` differs from the product, shown as "Tämä arvostelu on kirjoitettu
  vastaavasta tuotteesta", was written for another variant, such as another colour or a smaller
  kit, and the shown average includes it.
- The outlet of used and returned single items, `/fi/outlet/yksittaiskappaleet`, renders in the
  browser only, so a fetch of its HTML holds placeholders. Load
  `?query=<words>&filter%5Bcategory%5D=<id>&sort=price%3Adesc` in the tab, with category ids such
  as `phones_and_tablets` and `information_technology`, and read the `article` cards. A `page`
  parameter typed into the address is ignored: the next page comes from clicking its "Sivu 2"
  link. An item's own page opens as a `[role=dialog]` that gives its condition class, how long it
  was tried and its warranty, which can differ per item, such as 6 months for a display unit. A
  used item sold under its own product number, named "Käytetty", lists its box contents, which
  can leave out parts the new one has.
