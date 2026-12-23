# Collections (lane 3.3)

Groups of products, picked by hand or by rules, with the pages Collections and One collection (#32, #33) and their place in the
pages that were there before.

## Done

- **By hand**: products with a place each; move up, down and to a place, add, take out, each with Undo.
- **By rule**: price, option, name or tagline, type, stock, and a plugin's own field. All rules or any. What fits is asked in the
  database each time ([ADR 0032](../adr/0032-what-is-in-a-collection-is-asked-each-time.md)).
- **Order of both**: by hand, best sold, newest, price up and down, name.
- **The site**: in the menu with its place, on the home page, hidden; a name and a line in each language; an address that stays.
- **Products**: a column, a filter, a tile, a ready view "In no collection", and "Add to a collection" for the ticked rows.
- **One product**: its collections, and "Shown with this product" goes on with the same collections.
- **The editor**: ticks for the collections by hand, saved with the product, and the automatic ones it is in now. What somebody
  else did to its collections meanwhile stays, and the Undo of a save leaves only the collection that save put it in. A save that
  took it out of one offers no Undo, since its place in the order is gone.
- **Discounts**: collections and products are picked in the form, checked to be of the store, and named on One discount. A cart's
  line names its product alone; `Offers` reads the collections.
- **Files** of the products of one collection and of all collections (CSV).
- **Plugins**: `commerce:collections:rules`, `commerce:collection:side`, `commerce:collection:before_delete`, and the notices
  `created`, `updated`, `deleted`.
- **Samples** for the three stores.

## What the storefront calls

[agents/catalogue.md](../agents/catalogue.md), "What others call": `public_collections`, `public_menu_collections`,
`public_collection`, `Collections.query(collection, :shown)`, `CollectionWords.in_language/2`, `Collections.beside/2`.

## Measured with 100,000 products

On this Mac while four other lanes ran on it (a load of 35), so a quiet server is some times faster. Nothing is read but the page.

| Question | Time |
|---|---|
| the first 24 of a collection, by price, option, words or type | 20 to 530 ms |
| the same with "not sold out" | 620 to 770 ms |
| what the rules of one collection fit | 0.7 to 1.3 s, 2.4 to 3.4 s with "not sold out" |
| the counts of six collections, one query | 4.6 to 9.9 s, most of it the one with "not sold out" |
| the collections of 50 products; of the lines of a cart | 39 ms; 27 ms |
| the tabs and tiles of Products | 5.6 to 9.7 s, of which "In no collection" is 1.3 s |

The counts are the slow part. One query for each collection took 1.5 s for the six in place of 4.6 to 6.7 s, since PostgreSQL then joins in place of asking
row by row, but the page would ask more the more it shows. That is the first thing to change for a store of this size
(`Collections.standings/1`), with the count of units kept beside the product, which every "sold out" of Commerce works out anew.

## Not as on the boards, with why

- The order is a bar of choices and not a select: the page may draw no form control by itself.
- "View on the site" waits for the storefront, "Sales, 30 days" for the orders, Import for lane 8.1. None of them is drawn.
- "Best sold" counts the units sent in 30 days, from the stock log, until there are orders.
- No drag: `StepCards` has none. The move buttons work with the keyboard and on a phone.
- On All stores a master picks the store in the form of a new collection, and picks a store before the menu is put in order.
- The core has no menu of a site to write into, so the menu's order is kept on the collections and the storefront draws it.
- The sample "Best rated" is left out: it needs the stars of a reviews plugin, and there is none.

## Files for agents

- Updated: the guides (catalogue, offers, test-kit), usage rules (kinds, events, places, testing), glossary, todo, index, ADR 0032.
- Not needed: the skill and the guardrails (no new rule).

## Questions for the owner

None.
