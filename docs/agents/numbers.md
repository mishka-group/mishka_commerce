# Numbers: for an agent who changes it

The totals of a day, every sum a page shows, the page Overview, the bell and the search at the top.
Code: `lib/mishka_commerce/numbers/`. Page: `lib/mishka_commerce_web/live/admin/dashboard/overview/`, its cards in
`lib/mishka_commerce_web/parts/overview/`. Decisions: ADR 0011, 0090. Current.

## What others call

| Call | Answers |
|---|---|
| `Numbers.today/1`, `hours/1`, `span/2`, `goal/1` | the totals of a store, or of every store for a master, in a list with one row for each currency |
| `Numbers.ways/2`, `places/3`, `products/3`, `buyers/3`, `stores/3`, `week/1` | what only the orders know, grouped over the orders sold in the days of a span |
| `Numbers.average/1`, `change/2`, `percent/2` | an average order, a change against before (nil when there was nothing), a share |
| `Numbers.Needs.of/1` | what waits for a person, for the Overview and the bell |
| `Numbers.Rebuilding.rebuild/3` | counts days again, as after an import |

What the words mean (sales, an order sold, a day) is the moduledoc of `MishkaCommerce.Numbers`. Use it, and sum nothing on a page.

## What must stay true

- **A total moves in the transaction of what it counts** (`Orders.Changes.Sells`). Lock today's row first, older days after it, newest
  first: `Rebuilding` holds them in the same order.
- **A test order moves nothing**, and **two currencies are never added up**.
- **A sum is read as the person who asks**: `Numbers.Helpers.Scope.query/3`, which names the store and carries the policies. Never
  `authorize?: false` for a number.
- **One grouped read for a card**, however many rows. `test/mishka_commerce/numbers/readers_test.exs` counts them.
- **A need is one line with one path that settles it**, from a `MishkaCommerce.Plugin.Need` of its own area
  (`orders/hooks/needs.ex`). The bell asks for it on every page of the admin: one aggregate, no list.

## A card of the Overview

A module of `parts/overview/` with `load/3` and `render/1`, and one line in the table of `Parts.Overview.Cards`: its id, who may see
it, its lenses, and the areas of `MishkaCommerce.Topics` that make it old. `load/3` reads through `Frame.read/3`, so a read that
raises becomes the card's own short error with "Try again". `render/1` draws in `Frame.card/1`. The board
(`MishkaCmsCore.Dashboard.Board`) loads it, moves it, hides it and keeps that for each person.

A plugin's card is a slot, `commerce:overview:cards`, and becomes a widget by itself (`Cards.attach/1`).

## Traps already met

- `Ash.can(query, user, alter_source?: true)` runs the query itself and answers one **without** the policies in it. Give
  `run_queries?: false` too, as `Scope.query/3` does.
- `Ash.aggregate!` refuses a filter on a field with `filterable? false`: put the condition in a private calculation, as
  `in_dispute` of the order.
- The hook of the board is given no person: what depends on them is said after `Board.attach/2`, in `Cards.attach/1`.
- A drawing takes an amount as a float (`Frame.height/1`). Nothing else may.
