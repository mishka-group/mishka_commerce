# Orders: a guide of the area

Read this before you change `lib/mishka_commerce/orders/` or call it. Why it is so: ADR
[0007](../adr/0007-a-paid-checkout-becomes-an-order-by-one-upsert.md), [0033](../adr/0033-an-order-takes-only-what-is-its-own.md),
[0034](../adr/0034-an-order-is-what-was-bought-whole.md), [0035](../adr/0035-a-step-of-the-flow-is-a-row-that-is-never-lost.md),
[0037](../adr/0037-a-person-changes-an-order-by-its-new-bill.md), [0038](../adr/0038-an-order-keeps-how-far-it-is.md).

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
| what the tabs, filters and counts mean | `orders/order_list.ex`, `orders/counts.ex`; the table `__fragments/order_table.ex` |
| what a person does with its money | `orders/giving_back.ex` (refund, cancel and refund), `orders/paying.ex` (a link, "the money came"), `orders/unpaid.ex` (ends by itself) |
| changing one, making one | `orders/changing.ex` with `orders/bill.ex`, `orders/making.ex`; their windows `new_form.ex`, `change_form.ex`, `place_form.ex`, `refund_form.ex` |
| the pages Orders and One order | `live/admin/dashboard/orders/`, `live/admin/dashboard/order/`; `parts/orders/desk.ex` says what a person sees and may press, `order_banner.ex` what waits most, `order_moves.ex` what a press does |
| what a customer bought, what of a product was sold | `orders/sold.ex`; the cards `parts/orders/orders_of.ex` |
| the page Order flow | `live/admin/dashboard/flow/`; words, form and moves in `parts/orders/` |
| the sample stores | `orders/samples.ex` |
| test verbs | `MishkaCommerce.Test.Sales`, `MishkaCommerce.Test.FlowStepCase` |

## The calls, and what they promise

| Who | Calls |
|---|---|
| the checkout (5.1) | `Pay.checkout/2` with a snapshot. It never places an order itself: `Pay.place_order/1` for the buyer who comes back, the provider's word and the job all end in `Orders.Placing` |
| the pages of orders (5.2) | `MishkaCommerce.list_orders/1`, `get_order/2`, `get_order_by_number/2`, `order_history/2`, `note_on_order/3`, `move_order/3`, `step_order_back/3`, `hold_order/3`, `release_order/2`, `let_order_go_on/3`, `cancel_order/3`, `place_order_by_hand/3`; the calculation `missing`; `Pay.late/2` for money that came after a cancel; `Orders.path/1` and `Orders.next/1` for the steps |
| to have an order paid | `Pay.checkout_order/3`, with `test: order.test` and `state: order.state`. One that ended is refused |
| money and changes, from anywhere | `MishkaCommerce.give_order_money_back/4` and `cancel_and_refund_order/3`: one press, one id, never inside a transaction; `Orders.Changing.change/3`; `Orders.Making.make/2`; `Orders.Paying.link/3` and `came/2` |
| parcels | nothing: `Delivery.Follow` brings the order to where its parcels are, by `:system_follow`, and `:move` or `reached/3` moves the parcels (`Delivery.Bring`). See [delivery.md](delivery.md) |
| what a buyer follows | `MishkaCommerce.my_orders/1`, `my_order/2`, `my_order_lines/2`, `Orders.progress/1` |
| returns (6.2) | `Pay.refund/3`: the order counts its money again by itself. A refund kept as credit names the order (`Buyers.refund_as_credit/4`), so cancelling does not give it twice |
| emails, numbers | the signals in `orders/signals.ex`, sent in the transaction of what happened, and the notices of `usage-rules/events.md` |

## The amounts

Each is a `Money` ([money.md](money.md)), and the table refuses a row whose amounts are of two currencies or do not add up.

| On | Names |
|---|---|
| an order, `Orders.Facts` and the snapshot | `items`, `discount`, `delivery_price`, `tax_total`, `credit`, `total`; an order has `paid` and `refunded` too |
| a line | `unit`, `discount`, `tax`, `total` |
| the calculations of an order | `missing`: what is still to pay; `currency`; `worth`: the total as a number, for a sum |

`delivery` and `tax` of an order are the maps of how it is sent and who counted the tax. `delivery["price"]` is what the way cost before a
discount. An event of the history keeps an amount as `Amount.kept/1` writes it: read it with `Amount.held/1`.

An order that is changed at the rate it had loses the `ref` of its tax, since no service counted the new one.

## What the checkout has to pass

The snapshot is the one gate, and the order says for ever what is in it. A line keeps its `look` too (ADR 0046): the one it was given, else
that of the moment it was sold. Draw it with `<Components.swatch look={line.look} />`.

1. `customer_id` comes from the account that is signed in or from a person of the store, never from a typed email. It makes the order `named`:
   its buyer reads it, their credit and their segment's discounts are open, and a code is counted for them. Leave it out for a guest.
2. Price with the same buyer: `Offers.price/3` with `user:` for who is signed in, or `named: true` for a customer a person of the store
   picked. Give the whole answer as `discounts` whenever something is off.
3. The amount off is that of `discounts`, for the lines and for the delivery (`Answer.to_snapshot(offer, off: applied.delivery_off)`).
4. The currency is the store's. A shown currency is for reading.
5. `delivered: Kinds.needs_delivery?(sold)` on each line. A cart with one such line needs a delivery, settled for its address; one with
   none has `delivery: nil` and asks nothing for it. Give the delivery request the same: `Request.of_snapshot(snapshot, site_id, & &1.delivered)`.
6. Ask `Buyers.blocked?/2` before `Pay.checkout/2`. Orders do not.
7. Never place an order: `Pay.checkout/2`, then `Pay.place_order/1` for the buyer who comes back. `{:refuse, sentence}` is for the buyer;
   any other error is ours, and the job tries again.
8. A guest cannot read their order afterwards: no read is there yet (`TODO.md`).

## When something does not answer

- `Orders.Bill` gives `{:untaxed, sentence}` when the tax service refuses. The sentence is the seller's: who, why, what else they can choose and
  where to repair it. The forms put it on their field `tax`; ADR [0047](../adr/0047-a-seller-may-make-an-order-without-the-tax-service.md).
- `Orders.Paying.came/2` answers a sentence too, never the name of a provider's field.
- `live/admin/dashboard/sample_orders_test.exs` seeds the stores of `Hooks.Seed` and presses every button they offer. A new button on an order
  is walked by itself; a new state belongs in `orders/samples.ex`, so that it is.

## Who may

| Permission | Does |
|---|---|
| `order` | reads orders with their address and history, and writes a note |
| `order_move` | moves a step and takes it back, holds, releases |
| `order_place` | makes an order by hand, also with a customer's store credit, and changes one before it is packed |
| `refund` | gives money of an order back; with `order_cancel` it cancels one that is paid |
| `order_cancel` | ends an order |
| `payment` | lets an order go on of which only a part is paid |

Each of the last four needs `order` too. A packer has the first two.

News: `MishkaCommerce.Topics` says `order:<site>` and `area:orders`, with ids alone.

## What must stay true

1. One cart, one order. The lock on the cart comes first, and its unique index is the last guard (`at_once_test.exs`).
2. Everybody takes in one order: customer, discounts, credit, stock, number. Another order of locks is a deadlock.
3. No plugin and no courier is asked while the transaction is open. `before_place` comes before it, notices after the commit.
4. Test money pays no real order, and real money for a test order waits for a person (`whose_money_test.exs`).
5. A typed email opens nothing. Credit and a segment's discount need `customer_id`.
6. What was bought changes by `Orders.Changing` alone, whole and of the version the person saw. No other action accepts a name, a price or an
   address of a placed order.
7. An order that ended takes no money, stock or discount: `Placing.settled/3` looks at its state under the lock, and `Changes.Cancelled`
   ends the attempts in the same transaction (`late_money_test.exs`, `at_once_test.exs`).
8. Nothing is sent on a part of the money, until a person who works on payments says so (`Path.cleared?/1`).
9. A figure of orders leaves out `test`, and orders that ended where it counts sales.
10. A step is taken out, never deleted.
11. An order its buyer has already (`Path.handed?/1`) goes Placed, Paid, Delivered: `Counting.on_its_way/1` ends it when its money is there.

## Traps

- The windows Refund, Change and Ship to only weigh what was typed. The page asks with the amount, and then calls.
- A provider is asked beside the page (`start_async`), never in a press and never in a transaction.
- `Flow.steps/1` writes the steps of a store that has none yet, so it is no pure read.
- An order that was read may be old by the time it moves. `__changes/now.ex` reads it again, locked. Use it in every new move.
- No action of an order writes the log of events, so none waits for its lock. One that begins to calls `EventLock.wait/2` before
  `Now.locked/1` ([ash.md](ash.md)).
- A button and a window of One order are of the order the page holds: each press carries its id, and a question the way and the sum it was
  asked with. The page does nothing when one differs. A new event that acts goes into `@acts`.
- The counts of the flow page are of the orders that wait, over a partial index. Do not count all orders for a figure: page by key.
- `Ash.Signals` of a merge moves the orders of a customer. A new table with a `customer_id` needs its own line in `buyers/merge.ex`.
- `Taking.refusal/1` makes a sentence of what a buyer can act on. Any other error stays an error, and the job tries again.
