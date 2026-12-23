# Orders: a guide of the area

Read this before you change `lib/mishka_commerce/orders/` or call it. Why it is so: ADR
[0007](../adr/0007-a-paid-checkout-becomes-an-order-by-one-upsert.md), [0033](../adr/0033-an-order-takes-only-what-is-its-own.md),
[0034](../adr/0034-an-order-is-what-was-bought-whole.md), [0035](../adr/0035-a-step-of-the-flow-is-a-row-that-is-never-lost.md).

## Where things are

| What | Where |
|---|---|
| what the other areas call | `orders/orders.ex` |
| how an order is written | `orders/placing.ex`; what it takes `orders/taking.ex` |
| how its money stands | `orders/counting.ex` |
| the order, its lines, its history | `orders/order.ex` with its moves in `__fragments/order_moves.ex`, `order_line.ex`, `order_event.ex` |
| the steps of a store | `orders/flow.ex`, `flow_step.ex`; every change of the flow `__changes/in_flow.ex`; the way of one order `__helpers/path.ex` |
| the cards and the figures of the page | `orders/flow_row.ex`, `flow_report.ex`, `__changes/measure.ex` |
| what a plugin is told | `orders/facts.ex`; its own step `plugin/flow_step.ex` |
| the page Order flow | `live/admin/dashboard/flow/`; words, form and moves in `parts/orders/` |
| the sample stores | `orders/samples.ex` |
| test verbs | `MishkaCommerce.Test.Sales`, `MishkaCommerce.Test.FlowStepCase` |

## The calls, and what they promise

| Who | Calls |
|---|---|
| the checkout (5.1) | `Pay.checkout/2` with a snapshot. It never places an order itself: `Pay.place_order/1` for the buyer who comes back, the provider's word and the job all end in `Orders.Placing` |
| the pages of orders (5.2) | `MishkaCommerce.list_orders/1`, `get_order/2`, `get_order_by_number/2`, `order_history/2`, `note_on_order/3`, `move_order/3`, `step_order_back/3`, `hold_order/3`, `release_order/2`, `cancel_order/3`, `place_order_by_hand/3`; `Orders.path/1` and `Orders.next/1` for the steps |
| to have an order paid | `Pay.checkout_order/3`, with `test: order.test` |
| parcels (6.1) | `Orders.reached(order_id, "packed", site_id)`. It passes the steps before it, and said twice it changes nothing |
| what a buyer follows | `MishkaCommerce.my_orders/1`, `my_order/2`, `my_order_lines/2`, `Orders.progress/1` |
| returns (6.2) | `Pay.refund/3`: the order counts its money again by itself. A refund kept as credit names the order (`Buyers.refund_as_credit/4`), so cancelling does not give it twice |
| emails, numbers | the signals in `orders/signals.ex`, sent in the transaction of what happened, and the notices of `usage-rules/events.md` |

News: `MishkaCommerce.Topics` says `order:<site>` and `area:orders`, with ids alone.

## What must stay true

1. One cart, one order. The lock on the cart comes first, and its unique index is the last guard (`at_once_test.exs`).
2. Everybody takes in one order: customer, discounts, credit, stock, number. Another order of locks is a deadlock.
3. No plugin and no courier is asked while the transaction is open. `before_place` comes before it, notices after the commit.
4. Test money pays no real order, and real money for a test order waits for a person (`whose_money_test.exs`).
5. A typed email opens nothing. Credit and a segment's discount need `customer_id`.
6. What was bought never changes: no action accepts a name, a price or an address of a placed order.
7. A figure of orders leaves out `test`, and orders that ended where it counts sales.
8. A step is taken out, never deleted.

## Traps

- `Flow.steps/1` writes the steps of a store that has none yet, so it is no pure read.
- An order that was read may be old by the time it moves. `__changes/now.ex` reads it again, locked. Use it in every new move.
- The counts of the flow page are of the orders that wait, over a partial index. Do not count all orders for a figure: page by key.
- `Ash.Signals` of a merge moves the orders of a customer. A new table with a `customer_id` needs its own line in `buyers/merge.ex`.
- `Taking.refusal/1` makes a sentence of what a buyer can act on. Any other error stays an error, and the job tries again.
