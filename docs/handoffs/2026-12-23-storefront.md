# The storefront: what a visitor sees, and its admin page (lane 4.3)

To work here, start with [the guide of the area](../agents/storefront.md).

The shop itself (#7) and the page Storefront (#38).

## Unfinished

Not seen in a browser: the links to the pages of rules on the shop, the admin page in the dark, "View on the site" of a product and of a collection (tested), and
a block and a tag of a plugin. The slot `buy` is empty until the cart fills it.

## Done

- **A fresh store has its shop**: the page of all products, of one product and of a collection, seventeen blocks for the page builder, and the words of the
  shop in the languages of the site. A second run changes nothing, and a page somebody edited or moved stays theirs.
- **A collection** is a list of the shop kept to what is in it, in its own order until a visitor asks for another. The bar of the shop
  leads to those of the menu, and One collection leads to where a visitor finds it.
- **Reads as the visitor**: a draft, an archived product, one of another store, one a plugin keeps back and every closed field stay out of
  lists, searches, filters, sorts, feeds, the sitemap and structured data.
- **One price**: tax words, sale, "from", and the visitor's currency with what is charged. The words of the stock come from Stock.
- **Search and filters** by address and without JavaScript, words that mean the same, and a count of what found nothing.
- **Feeds**, pages of rules, titles, structured data, `hreflang`, the sitemap.
- **Plugins** add a page of rules, a search, a feed, a tag and a block, each with a contract, a case and an example.
- **A store of a test** has no pages of the shop until it asks (`Test.Storefront.furnished/1`, `@tag store: :shop`): writing them compiles
  each page, which made every test slow.
- **The look** of a product with no photo and the swatches of an option are the shared ones (ADR 0046).
- **An update** brings its newer blocks and pages to a store from the page Storefront. A block somebody edited is changed only when asked.
- **The page Storefront**, with its rows as gervaz tables and its form in a window. "View on the site" on One product, "Who sees what" on
  Languages, and a check of the shop's pages in the CMS's "check and repair".

## Measured with 100,000 products

One product with one variant, one text, one photo each, and 30,000 sales, read by a guest, 24 to a page, on a busy laptop. The middle of three.

| What | Time |
|---|---|
| the shop, by newest or by price, page 1 to 40 | 0.16 to 0.3 s |
| the shop by name | 0.6 to 1.0 s |
| filters: price, stock, an option | 0.13 to 0.35 s |
| a search: a common word (9,750 found), two words, a SKU, nothing found | 0.35 s, 0.3 s, 0.02 s, 0.02 s |
| a search: Japanese 抹茶, a word that is in every product, one letter | 0.3 s, 1.0 s, 0.75 s |
| a search in the admin's products | 0.4 to 0.6 s |
| a collection of all of them, in its order, best sellers first or newest | 0.2 to 0.5 s |
| a collection of 2,000 by hand | 0.1 s |
| a search in one of 50,000, filled a moment ago and not yet known to the database | 0.5 to 0.8 s |
| the page of a product; the products beside it | 0.09 s; 0.56 s |
| the feed, built by a job, 65 MB read out; a file of it sent | 117 s; 0.34 s |

Before this lane looked: a common word 1.7 s, best sellers first 1.8 s, beside a product 1.7 s. The order by name still reads the name of
every product that fits.

## After the first walk

- **Search** reads every language with functions of our own (ADR 0048), in the shop and in the admin's products and stock. A migration
  brings them, so an installed store runs `mix ash.codegen` and migrates.
- **Options and values** have words in each language, and one identity (ADR 0049). A draft of the editor kept from before shows no boxes
  for them until it is opened anew. A site that changes its main language keeps the old identities.
- **Rules**: the page Storefront names what an open shop has not published. Our text can be read there and published. A page that
  says who sells (`terms`, or a plugin's with `seller: true`) reads the settings of the store as the actor: a keeper who may not open
  them gets a line in place of the details, and cannot start or publish that page, a draft by somebody else either. The phone goes in
  only when a holder of the settings turns it on.

The searches are of 23 December, after ADR 0048, with a Japanese text for each product too and three other builds on the same laptop.

## Files for agents

The guide of the area, ADR 0039 to 0045, the glossary, the test kit, `usage-rules/` (kinds, events, places, testing), `TODO.md`,
`FRICTION.md`.

## What the next lanes call

The cart and the checkout: "What the cart gets" in the guide. Emails (5.3): `Policies.links/2` and `Address.product/2`.

## Different from the board and the issue

- "0.4 s", the time a page takes, is a number nobody measures, so the tile says how many pages were seen in 30 days.
- The pages of the cart, the checkout and the account are not listed until they exist.
- A collection has one address in every language, and its card borrows the photo of a product: it has none of its own.
- No tag loads, since the CMS has no notice that asks a visitor (ADR 0042), and the card says so.
- A currency is picked in the address and not from the country of the visitor (ADR 0040, 0042).
- "Visits and tags" has no link to a report until Reports exists.

## Guessed

- Who keeps the storefront may publish its pages with no right to the CMS's pages (ADR 0045).
- Every text to begin a page of rules with is a first wording and no legal advice, and says so.

## Next

Lane 5.1, the cart: fills `buy`, adds its pages to `Pages.kinds/0`, and obeys the switches of the checkout.
