# Catalogue: for an agent who changes it

Products with their words, options, variants, photos and sets, and the pages Products, One product, the editor,
Collections and One collection.
Code: `lib/mishka_commerce/catalogue/`. Pages: `lib/mishka_commerce_web/live/admin/dashboard/products/`, `product/`, `product_edit/`, `collections/` and `collection/`,
their parts in `lib/mishka_commerce_web/parts/catalogue/`. Decisions: ADR 0004, 0013, 0019, 0025, 0032, 0036. Current.

## Where things are

| Need | Read |
|---|---|
| what a product is, its states and actions | the moduledoc of `Catalogue.Product` |
| how a product is saved with its parts | `Catalogue.Content` and `catalogue/content/` |
| the table and the forms of a product | the fragments `ProductAdmin`, `ProductFilters`, `VariantAdmin` in `catalogue/__fragments/` |
| the page that adds and edits | `Live…ProductEdit.Index`, then `parts/catalogue/editor/`: `Draft` (the rows as typed, pure), `Check` (its mistakes and what the save sends), `Held` (reads the form), `Events`, `Picks`, `Validation`, `Submit` (its handlers) |
| what was typed and not saved | `Catalogue.KeptEdit`, one row for each person and product |
| what a line of the list says | `Catalogue.Calculations.Listed`, one batched calculation |
| what a collection is, its actions | the moduledoc of `Catalogue.Collection`; its rows by hand in `CollectionItem` |
| what is in one, in which order, how many | `Catalogue.Collections`, the only place that turns a collection into a query |
| whether a product is sold out, its least price, and how many of its variants are on sale, low and sold out | `Catalogue.OnSale`, the only writer of `sold_out`, `price_from`, `on_sale_variants`, `low_variants` and `sold_out_variants` |
| a number that comes after the page | `Shared.Counting` for a page, `Parts.Catalogue.CollectionCount` for a part of it |
| what a rule can look at | `Catalogue.CollectionFields`; the shape and the checks shared with segments are `conditions/` |
| the forms and tables of the two pages | the fragments `CollectionList` and `CollectionForm`, and the resources with no table `CollectionRow`, `MenuEntry`, `AddForm`, `RuleForm` |
| what a button of them does and undoes | `Parts.Catalogue.CollectionMoves` |
| the tests | `test/mishka_commerce/catalogue/`, `test/mishka_commerce_web/live/admin/dashboard/product*_test.exs` |

## What others call

| Call | Promise |
|---|---|
| `create_product`, `update_product` with `content:` | the whole product or none of it. A list given is the whole list; an error's path is `[:content, :variants, 2]` |
| `Catalogue.counts/1` | the tabs, tiles and foot from one count: it adds up what the products keep, and asks no stock |
| `Catalogue.each_product/3`, `Catalogue.reprice/2` | many at once, each in its own store; more than 100 raises, so a page refuses first, in words |
| `load: [:look]` on a product, a variant or a shelf | what it is drawn with, one `Catalogue.Look`, by `Components.swatch/1`. `options: [:swatches]` has what each value of a picker shows |
| `public_*` calls and relationships | the only way a visitor reads |
| `Catalogue.ToSell.of/3` | units a buyer can have, a set through its parts |
| `Catalogue.Kinds` | the one door to a product kind; a kind that fails refuses the sale and breaks no page |
| `Catalogue.Holds.free/3` | whether variants may go; `Stock.keeps/2` is its one holder, the next holder is a line in `Holds` |

| `public_collections`, `public_menu_collections`, `public_collection(slug)` | what the site may show: no hidden and no deleted one, and without their rules |
| `public_products_in_collection(slug, %{language: language}, page:, tenant:, actor:)` | **the page of a collection on the site**: its products in its order, read as the visitor. None of a hidden, a deleted or another store's collection, no draft, no closed field. One without words in `language` is there in the first language it has (`ShopLanguages.to_read/2`). `slug` is the collection's |
| `Collections.count(collection, :shown)` | how many the site shows, `{:exact, 12}` or `{:at_least, 1_000}`; `:every` as the third counts them all |
| `CollectionWords.in_language/2` | its name and line in the first language of `ShopLanguages.to_read/2` that has them |
| `Collections.beside/2` | live products of the same collections, for "Shown with this product"; `beside_ids/2` for their ids alone |
| `Collections.faces/3` | the product that lends its photo to each of several collections |
| `Collections.ids_of/2` | the collections of each product of a cart, in a fixed number of queries |

`Collections.query/1` is the admin's: it reads as the system, drafts and closed fields too. Never give it to a visitor.

## What must stay true

- **Whatever changes the stock or a price ends in `Catalogue.OnSale`**, last and once in the transaction (ADR 0036). The calls of
  `MishkaCommerce.Stock` do it already. A new action that writes a variant's price, `active`, `low_from` or `count_stock` past a product's save
  calls `OnSale.of_products/2`. A query filters by `sold_out`, `price_from` and `runs_low`; `*_now` are for the check alone.
- **A page draws its rows first and counts after**, up to 1,000 ("1,000+"), again at most once in a minute when others change
  something, and at once when the person did (`Counting`).
- **A count names its store**, with two stores in its test.
- **Being put in a collection does not change the version of a product.** So the editor sends `collection_ids` only when a tick
  changed, and `Editor.Words.together/3` does those changes to what is true now. The Undo of a save does the same.
- **What is in a collection by rule is asked, never kept** (ADR 0032). A new screen takes `Collections.holding/1` or `in_one/2` into its
  own query; it never reads the ids first.
- **Only `Collection`'s own actions write `CollectionItem`**, under a lock of the collection, so two people who add at once give no
  place twice. The menu's order locks the store's rows by id and then reads them again: under READ COMMITTED a sorted locking read
  gives the old order.

- **Only a product's own save writes its parts** (`Checks.FromProduct`). Texts, variants, photos and set rows have no
  save of their own.
- **An option and a value have one identity** (ADR 0049): compare, filter and store the `name` and the `values` of `OptionType`, and show
  the words of `OptionWords.in_language/2` or `options_label(language: …)`, in the language the name beside it is in.
- **A stale save is refused**: `version` goes up with each save, and the form says who changed what (`EditedByPeople`).
- **A product on sale can be sold**: `Sellable.missing/1` runs before it goes live and after each change to a live one.
- **Cost, tags, the low mark, a kind's data and the draft's step are closed** to filters and sorts for everyone. A page
  that needs one asks a private calculation with an argument, as `found_by` does (AGENTS.md, rule 25).
- **Plugins are asked before the transaction and told after commit** (the shared `Ask` and `Tell`,
  [events-and-plugins.md](events-and-plugins.md)). A set that follows a part's price is told by its own `:system_touch`.
- **A set whose price follows its parts** changes in their transaction (`SetPrice`), and each is told.
- **No page works out a photo, a colour or an icon** (ADR 0046). `Look.of/3` is the one place, `Looks` reads for it, and a colour
  reaches a `style` only after `Look.color/1`. The editor gives it the facts of the draft (`Draft.facts/2`), so it shows a look before
  the save.
- **A live product may lose its last photo** when its picture is thrown out of the library. It stays live, as a tile, and can be saved.
  Its own save cannot take the last one off, and none goes live without one.
- **Limits**: 3 options, 24 variants, 8 photos, 12 parts, 8 related, 100 rows at once. More is refused, never cut off.
- **A list costs the same number of queries for two rows and nine**; `products_test.exs` counts them.

- **The editor saves once**: every card writes into the one field `draft`, and `Submit` sends the product with its whole
  `content:`. A card that saves by itself breaks ADR 0019.
- **What was kept is offered until something is typed**: from then on the new words take its place, and the banner says so. A keep that
  fails is said on the page and never stops it.
- **No secret is kept with an edit**: `Held.fields/1` takes out what a kind's struct names as one, of the product and of
  each variant, and `kind_data` refuses one (`Kinds.cast/4`), since that column is not sealed.

## Traps already met

- A key of a row in the draft stays the same while its option values change: that is what keeps its price and code.

- Two variants that swap a SKU in one save are refused by the unique index: `TODO.md`, "Catalogue".
- AshEvents refuses an atomic change of a row it writes down, so the version counts up from the row that was read.
- A row action on All stores needs `multitenancy :bypass_all` said before an aggregate loads: use `:master_get`.
- A button to a page of a later lane is `Shared.Pages.path/2`, `nil` until its route is there.
- An Undo takes back only its own change: a product changed since is left and named (`Parts.Catalogue.Moves`).
