# Carts: for an agent who changes it

What a buyer is about to buy, from the first press to the thanks. Code: `lib/mishka_commerce/carts/`, the addresses in
`lib/mishka_commerce_web/controllers/cart_controller.ex`, the blocks in `priv/kit_src/`. Decisions: ADR
[0020](../adr/0020-a-payment-settles-only-its-own-stored-attempt.md), [0066](../adr/0066-every-page-a-visitor-sees-is-a-page-of-the-site.md),
[0070](../adr/0070-a-press-answers-the-whole-cart.md), [0071](../adr/0071-a-try-to-pay-is-named-by-what-is-asked.md),
[0072](../adr/0072-who-comes-back-from-paying-is-known-by-their-session.md).

## Where things are

| What | Where |
|---|---|
| every press of a buyer | `carts.ex`: `shown/2`, `add/3`, `set/3`, `code/3`, `write/3`, `deliver/3`, `units/1`, `sells?/1` |
| whose cart it is | `who.ex`: a session, a user, or both. A guest's cart is moved at sign-in by `claim.ex` |
| the rows, always read and written here | `rows.ex`; `cart.ex` and `cart_line.ex` hold them. A line keeps no price that counts |
| what a line is now: its price, its stock, what is wrong with it | `goods.ex`: a fixed number of reads, however many lines |
| what it all comes to | `pricing.ex`: `Bill`, `Offers`, `Delivery`, `Pay.Tax`, in the order of an order made by hand |
| what a page shows | `shown.ex`: the whole answer, said and formatted |
| the fields of a country | `places.ex`; what was typed and what is wrong with it: `form.ex` |
| the press to pay, and the way back | `paying.ex`; the page after it: `thanks.ex` |
| the blocks' own side: their state, and how they tell each other | `blocks.ex` |
| how much one visitor may do | `limits.ex` |
| the test verbs | `MishkaCommerce.Test.Carts`, as a buyer: `adds`, `sets`, `codes`, `writes`, `takes`, `pays`, `signs_in_here` |

## A block of the cart

A block is stateful (`handle_event` in its template), and holds no rule: it calls `Carts.Blocks.pressed/5`, which presses, keeps the answer and hands
it to the other blocks of the page by their names. A new block that shows the cart is added to `Blocks.names/0`, else it stays as it was
after a press. `blocks_together_test.exs` proves it on a real page.

A press with no socket yet, or from a page the CMS keeps for every visitor, is a plain form to `POST /commerce/cart/add` or
`POST /commerce/checkout/pay`, answered with a 303.

## What must stay true

1. Nothing a browser sends is a price, a sum, a currency or the id of a cart or a customer. A field of that kind is not read.
2. A page asks as many queries for thirty lines as for one. `cart_test.exs` counts them.
3. No name, email or address is in an address of the site, a log, a notice, a question or telemetry. `checkout_test.exs` looks.
4. A provider is asked outside of every transaction, and only through `MishkaCommerce.Pay`.
5. Units are held by the press to pay and by nothing before it. Whatever changes the cart gives them back.
6. A page that is there is its seller's and is never written again. A shop made before the cart has no buy button on its pages until its
   seller puts one in, or deletes the page and presses "Make it again". The check of the site says so.
7. `Carts.sells?/1` is false while the page of the cart, the checkout or the thanks is not shown.
8. The pages of the cart, the checkout and the thanks are kept nowhere, are in no index and take no script of the site.
9. The tax of a pickup is counted at the place it is picked up: the country of the store and the postcode in the address of the place. A
   place that names none asks the buyer for the postcode where they live (`Pricing.counter_known?/1`).
10. A way to pay by hand says itself which delivery it goes with (`Pay.Ways.picked_up?/1`): the courier's cash with a parcel, the counter
    with a pickup.
11. In a lab, turn off the plugin `provider_tax` and the providers of the store first: a whole address at the checkout asks the provider for
    its tax, also with made up keys.

## A cart that is left

| What | Where |
|---|---|
| when it counts as left, and when each reminder goes | `recovery.ex`, from the settings and the switches of the emails |
| whether this buyer may be written to now, in one sentence if not | `reminding.ex`, `refusals.ex`. The mail asks again as the letter leaves (`still?/2`) |
| what the jobs and a press do | `__changes/leave.ex`, `__changes/remind.ex`; a sent one is a `cart_reminder.ex` |
| the link of a letter | `back.ex`: a copy of the goods, never the cart ([ADR 0131](../adr/0131-the-link-of-a-reminder-gives-a-copy-of-the-goods.md)) |
| it was won back | `won_back.ex`, on `order.placed` |
| its numbers | `left_figures.ex` |

- `updated_at` is the last press of the buyer. The jobs keep it, else a reminded cart would never be 30 days old and its email never forgotten.
- Only who said yes to news at the checkout, or as a customer, is reminded. A yes taken back counts as no.

## Left for the lanes after it

| Lane | It finds |
|---|---|
| the buyer's account (6.4) | `Who.of/2` with a user, and the address a buyer typed last |
| tracking, returns (6.1, 6.2) | the page of the order of the emails (`commerce:order_link`), which the thanks lead to |

## The snapshot

What is being bought, frozen. Each attempt to pay keeps its own (`MishkaCommerce.Pay.Checkout`), and the order is written
from it, never from the cart as it is by then.

| Call | Promise |
|---|---|
| `Snapshot.builder/1` | the only way to make one, for the cart, a plugin and a test. It refuses amounts that do not add up, a cart with no line and a key it does not know |
| `Snapshot.of/1` | the one an attempt keeps, read back through the same rules. `nil` for an attempt that pays an order there already is |
| `Snapshot.dump/1` | the plain data that is stored |

## What must stay true of it

1. Every amount is a `Money` of `currency` ([money.md](money.md)). The sums are in the moduledoc, and
   `test/mishka_commerce/carts/snapshot_test.exs` holds them.
2. A code on the whole cart is shared out over the lines, since the tax and a refund are of a line.
3. A new field has a default or is optional: attempts that are stored already are read through the new shape.
4. It names a buyer and an address, so it is `sensitive?` on the row and is in no log, telemetry or job.
5. `customer_id` says that the shop knows who it is, and is never looked up by a typed email. `credit` needs it (ADR
   [0033](../adr/0033-an-order-takes-only-what-is-its-own.md)).
6. A delivery that is not known to be settled is refused: an estimate, one that still `depends_on` something, a key of no known kind, or
   one that is sent and has no address. Pickup needs none.
7. What has to be sent has a delivery. A line is `delivered` unless its cart says it is not, and with no delivery nothing is asked for one.
8. What is off is what `discounts` takes off, for these lines and in this currency.
9. A plugin's own data goes into `custom`, whose names are kept as they were given.
