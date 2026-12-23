# The storefront: what a visitor sees, and its admin page (lane 4.3)

To work here, start with [the guide of the area](../agents/storefront.md).

The shop itself (#7) and the page Storefront (#38).

## Unfinished

The gate has not run, nothing was seen in a browser yet, and the measurement with 100,000 products is not made.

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
- **The page Storefront**, with its rows as gervaz tables and its form in a window. "View on the site" on One product, "Who sees what" on
  Languages, and a check of the shop's pages in the CMS's "check and repair".

## Measured with 100,000 products

Not measured yet.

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

1. The shared look of products in `Storefront.Look` and `commerce-picture`, with swatches for an option's values.
