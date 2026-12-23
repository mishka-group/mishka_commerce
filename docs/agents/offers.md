# Discounts and segments: a guide of the area

Read this before you change `lib/mishka_commerce/offers/`, `buyers/segment*`, their pages, or call them. The calls with
every option are in the moduledoc of `MishkaCommerce.Offers`; why it is so is in ADR 0026 to 0029.

## Where things are

| What | Where |
|---|---|
| what checkout and orders call | `offers/offers.ex`: `price/3`, `take/3`, `give_back/2`; `try_out/3` for the seller |
| the count itself, pure | `offers/apply.ex`; its shapes beside it: `Cart` with its `Cart.Lines`, `Offered`, `Offer`, `Applied` with its `Applied.Parts`, `WhyNot` |
| a row and a buyer made into an `Offer` | `offers/facts.ex`, the only one who asks who the buyer is |
| the rows | `offers/discount.ex`, `discount_code.ex`, `discount_use.ex`; the list and the form in `__fragments/discount_list.ex` |
| codes: made, written, given back, looked up | `offers/codes.ex`; above 500 asked for at once, the job `:make_rest` of the discount: `offers/more_codes.ex` |
| wrong tries and who is told | `offers/guesses.ex` |
| what a kind gives, and plugins' kinds | `offers/kinds.ex`, `plugin/discount_kind.ex` |
| the numbers of the pages | `offers/figures.ex`: the database adds up, and no read answers more than a few rows |
| segments: who fits, how many, joined and left | `buyers/segments.ex`; the fields a condition may look at in `buyers/segment_fields.ex`; the shape of one condition in `conditions/condition.ex`, and what a collection's rules share with it in `conditions/conditions.ex` |
| the pages | `live/admin/dashboard/discounts/`, `discount/`, `segments/`; their words and cells in `parts/offers/`, `parts/buyers/segment_*.ex` |
| test verbs | `MishkaCommerce.Test.Offers`: `discount`, `segment`, `price`, `buys`, `cancels` |

A line of a cart needs its `product_id` alone. `Facts.gathered/2` reads which collections the product is in, at the price, in "Try
it on a cart" and again as the order is placed, so a product that left the discount's collection between the two is refused.

## The calls, and what they promise

| Call | Promise |
|---|---|
| `Offers.price(cart, site_id, opts)` | always a price; writes nothing; a code that does not count is in `why_not`. It asks plugins: no transaction may be open |
| `Offers.take(applied, order, site_id)` | inside the order's transaction. Every rule is judged again and the price worked out again: `{:ok, uses}`, or `{:refuse, sentence}` and nothing to keep. Twice is once |
| `Offers.give_back(order_id, site_id)` | inside the cancel's transaction. The uses are free again, once |
| `Segments.holds?(segment, customer)` | whether this one buyer is in it now |
| `Segments.query(conditions, site_id)` | who fits, as a query. It is read without a policy: check the customers' right first |

Locks, in this order: the order's own rows, **customer, discounts by id, code**, then the stock's.

## What must stay true

1. `Apply.apply/2` reads nothing and asks nobody. The parts add up to the whole and no line goes below zero.
2. A rule that `price/3` judges is judged in `take/3` too, with the row held. A new rule goes into `Facts.closed` or
   `Apply.why_not`, which both use, and into `test/mishka_commerce/offers/border_test.exs`.
3. `uses_count` moves only in `take/3` and `give_back/2`. The limit of a code is in the filter of its update and in a check of the table.
4. A code comes from `Codes.word/0` and from nowhere else. No code is in a log, an error, an event, a broadcast or telemetry:
   `test/mishka_commerce/offers/quiet_test.exs` walks them all.
5. To a buyer an unknown, draft, paused and not yet started code read the same. The whole reason is `told_staff`.
6. No count that strangers fill refuses a buyer. The count of the whole store only tells the sellers.
7. A state is the calculation `state`, for a row, a filter and a number. No job turns it.
8. A segment is its conditions. `SegmentMember` is for the table and the events, and decides nothing.
9. An Undo puts back what its own save changed (`Changes.WhatChanged`), and is refused once somebody changed the same since.
10. A discount never widens by itself. No product and no collection means everything, no segment means everybody, so once all
    it was for is deleted a save that empties the scope is refused (`Validations.NeverWider`) until `for_everything` or
    `for_everybody` says it on purpose. Meanwhile its state is `:idle`, it gives nothing and counts nowhere as running.
11. What a question asks runs as a function handed to `Ask.ask/4`. An event name of the page is open to whoever can send one.

## Traps

- The answer of `price/3` is typed by nobody but comes back late: never trust its amounts in an order, `take/3` does not either.
- `price/3` with a `customer` and no `orders_before`, or with a code and no `visitor` and `address`, raises. That is meant.
- A seller may hold discounts and not buyers. Read `segment_name`, not `segment.name`: the relationship is nil for them.
- A guarded_struct reads the keys of a map as names. A map by a line's id is a `dynamic_field`, which leaves them alone.
- What a plugin's kind keeps in `data` is built by the plugin's own settings module (`fields/0`, `Kinds.cast/3`) before it is saved, and is a
  plain map in the row. What a segment's condition may be is judged by `Condition.builder/1`, for the form and for every other way in.
- Which numbers a kind needs is checked on the row as it will be, so in an Ash validation (`Gives`): a guarded_struct of the resource sees only
  what was sent.
- An action in the event log (`only_actions`) takes no atomic change: `codes_waiting` moves by `:system_wait`, with the row locked.
- Every amount is a `Money` in the cart's one currency, which `Cart.builder/1` holds. Which discount saves more is asked with
  `Amount` as the sorter, never with `>` or `Enum.max/1`: the digits mislead (9.00 against 10.00).
- `Offers.take/3` still takes `sales_minor`, and `Carts.Snapshot` compares through `WholeNumbers`, until the orders have moved.
- `FOR UPDATE` and an aggregate do not go together: hold the row with `MishkaCommerce.system_lock_discount/2`, then read.
- On All stores the actor has no store. An action takes `Moves.as/2`, a table inside a page `AdminSite.acting/2`.
- Money of a store with no rate is named (`unrated`, and `:no_rate` of `month_in_dollars`), and never drawn as zero.
- On All stores a row's money is `month_in_dollars`, since rows of different currencies stand together. A store's own list shows its own.
- 200 tries in a test are `Guesses.watch/1`, not 200 prices.

- Deleting something a discount can be for says how many are only for it: `Words.only_for/1` ends the question. A page that
  shows discounts hears it on the area `products` (`Offers.naming/2`).

## To add something

- **A condition on buyers**: a map in `SegmentFields.all/1` and a clause of `holds/2`. The form, the ideas and the card draw it.
- **A kind of ours**: `Kinds`, `Apply.off/5`, `Changes.Runs` (which numbers it keeps), `Validations.Gives`, the words in
  `Parts.Offers.Words`. Of a plugin: `use MishkaCommerce.Plugin.DiscountKind`, proved with `Test.DiscountKindCase`.
- **A plugin's condition**: `use MishkaCommerce.Plugin.SegmentField`, proved with `Test.SegmentFieldCase`.
- **A part of the page**: `use MishkaCommerce.Slot, place: Events.discount_side()` or `Events.discount_actions()`. It gets
  `record` (the discount) and `user`.
