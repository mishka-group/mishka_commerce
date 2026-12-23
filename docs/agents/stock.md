# Stock: for an agent who changes it, or sells from it

What is on a shelf, what is held and what is on its way, and the Stock page. Code: `lib/mishka_commerce/stock/`. Page:
`lib/mishka_commerce_web/live/admin/dashboard/stock/`, parts in `lib/mishka_commerce_web/parts/stock/`. Decisions: ADR 0006 and
0024 (what is held), 0025 (who may not be written to). Current.

## What carts, orders, shipments and returns call

`MishkaCommerce.Stock` is the only door. Its moduledoc has each call, when to use it and what it promises. In one line:
all or nothing, never more than there is, no deadlock, safe to run again. To call it right:

1. Lock the cart, then the order, then the customer, then call. The stock locks the hold, then the levels by variant and
   place.
2. Call it inside your transaction and return its `{:error, %Stock.Short{}}`: that rolls yours back.
3. A page of the shop shows `Stock.notes/2`, words and never a number. `Stock.free/2` is the number, for the admin.

| Module | Its part |
|---|---|
| `Stock.Keep` | what a hold keeps, and how it comes to keep something else |
| `Stock.Levels` | the one atomic update of a level |
| `Stock.Ledger` | a level and its line in the log, together |
| `Stock.Units` | a cart's lines as units, a set as its parts |
| `Stock.Shelf` | the list of the page, counted in one query |
| `Stock.Check` | whether the numbers add up, and how they are set right |

A shelf, a batch and a line of the log say what they look like: `load: [:look]`, drawn by `Components.swatch/1` (ADR 0046).

## What must stay true

- **Every change of a shelf goes through `Ledger`**, so a level is the sum of its moves. A test ends with
  `assert_adds_up/1` (`MishkaCommerce.Test.Stock`).
- **What moved the stock ends in `Signals.look/2`**, with every variant it touched, once and last: it tells what ran low and keeps
  `sold_out` and the counts of low and sold out variants of the products true (`Catalogue.OnSale`, ADR 0036). It locks the products after the levels, so a caller takes no
  level after it.
- **One row ends a hold** (ADR 0024): the sale, the buyer who leaves and the clock update it where it still is `held`.
- **An atomic update whose filter says "there is enough"** is the check and the write in one. Never read, then write.
- **A count says what it counted**: with a `location_id` that place alone, and `seen` is of that place too; without one all
  places together. The page's count is of one place wherever a store has several (`counting`, a table of its own whose
  fixed filter `place` names it), so what was typed for one shelf is never saved for another. What is sold
  ahead stays owed after a count and is never written as units on a shelf.
- **A day is the store's day** (`Helpers.TimeZones`), in the days until a batch and in the name of a count.
- **Plugins are asked about what a person does, once** (the shared `Ask`), and never about what an order does.
- **`commerce:stock:ran_low` and `came_back` are told once a crossing**, by the mark (`StockMark`), and not from a number a
  page read.
- **A buyer's address leaves through `Stock.letter/2` alone.** A notice carries the request's id. An address that said
  stop is in `Store.Mailbox`, outlives its variant, and is ended by its owner only.
- **`tell_me_when_back` answers the same** for an address it knows, one it does not and one that stopped.

- **A product is called by the main language of its store** (`Stock.Calculations.Called`), as in the catalogue.

## Traps already met

- A table reads a record again without its filters (`Gate.records/2`), so what a cell of the count needs is in `preload` and
  never loaded by a filter's `apply`: the grid saved the total of all places once for that.
- A race is proved on real connections (`Test.AtOnce`), and any other error than the expected refusal fails it: a
  deadlock looked like a refusal once.
- `Ash.bulk_update` with a nested action that fails rolls back the outer transaction and loses the error's path:
  `rollback_on_error?: false`, as in `Stock.count/2`.
- Loads over every store need `multitenancy :bypass_all`; plain `:bypass` leaves the nested ones without a tenant.
- `stock/__actions/` holds the manual and generic actions. `stock/sheet.ex` reads one variant, place or batch for the page.
