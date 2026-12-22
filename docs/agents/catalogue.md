# Catalogue: for an agent who changes it

Products with their words, options, variants, photos and sets, and the pages Products, One product and the editor.
Code: `lib/mishka_commerce/catalogue/`. Pages: `lib/mishka_commerce_web/live/admin/dashboard/products/`, `product/` and `product_edit/`,
their parts in `lib/mishka_commerce_web/parts/catalogue/`. Decisions: ADR 0004, 0013, 0019, 0025. Current.

## Where things are

| Need | Read |
|---|---|
| what a product is, its states and actions | the moduledoc of `Catalogue.Product` |
| how a product is saved with its parts | `Catalogue.Content` and `catalogue/content/` |
| the table and the forms of a product | the fragments `ProductAdmin`, `ProductFilters`, `VariantAdmin` in `catalogue/__fragments/` |
| the page that adds and edits | `Live…ProductEdit.Index`, then `parts/catalogue/editor/`: `Draft` (the rows as typed, pure), `Check` (its mistakes and what the save sends), `Held` (reads the form), `Events`, `Picks`, `Validation`, `Submit` (its handlers) |
| what was typed and not saved | `Catalogue.KeptEdit`, one row for each person and product |
| what a line of the list says | `Catalogue.Calculations.Listed`, one batched calculation |
| the tests | `test/mishka_commerce/catalogue/`, `test/mishka_commerce_web/live/admin/dashboard/product*_test.exs` |

## What others call

| Call | Promise |
|---|---|
| `create_product`, `update_product` with `content:` | the whole product or none of it. A list given is the whole list; an error's path is `[:content, :variants, 2]` |
| `Catalogue.counts/1` | the tabs, tiles and foot from one count |
| `Catalogue.each_product/3`, `Catalogue.reprice/2` | many at once, each in its own store; more than 100 raises, so a page refuses first, in words |
| `public_*` calls and relationships | the only way a visitor reads |
| `Catalogue.ToSell.of/3` | units a buyer can have, a set through its parts |
| `Catalogue.Kinds` | the one door to a product kind; a kind that fails refuses the sale and breaks no page |
| `Catalogue.Holds.free/3` | whether variants may go; `Stock.keeps/2` is its one holder, the next holder is a line in `Holds` |

## What must stay true

- **Only a product's own save writes its parts** (`Checks.FromProduct`). Texts, variants, photos and set rows have no
  save of their own.
- **A stale save is refused**: `version` goes up with each save, and the form says who changed what (`EditedByPeople`).
- **A product on sale can be sold**: `Sellable.missing/1` runs before it goes live and after each change to a live one.
- **Cost, tags, the low mark, a kind's data and the draft's step are closed** to filters and sorts for everyone. A page
  that needs one asks a private calculation with an argument, as `found_by` does (AGENTS.md, rule 25).
- **Plugins are asked before the transaction and told after commit** (the shared `Ask` and `Tell`,
  [events-and-plugins.md](events-and-plugins.md)). A set that follows a part's price is told by its own `:system_touch`.
- **A set whose price follows its parts** changes in their transaction (`SetPrice`), and each is told.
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
