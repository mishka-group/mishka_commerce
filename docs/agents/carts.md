# Carts: for an agent who changes it

What a buyer is about to buy. Code: `lib/mishka_commerce/carts/`. Today it holds one shape, `MishkaCommerce.Carts.Snapshot`;
the cart itself and the checkout come with lane 5.1. Decision:
[ADR 0020](../adr/0020-a-payment-settles-only-its-own-stored-attempt.md).

## The snapshot

What is being bought, frozen. Each attempt to pay keeps its own (`MishkaCommerce.Pay.Checkout`), and the order is written
from it, never from the cart as it is by then.

| Call | Promise |
|---|---|
| `Snapshot.builder/1` | the only way to make one, for the cart, a plugin and a test. It refuses amounts that do not add up, a cart with no line and a key it does not know |
| `Snapshot.of/1` | the one an attempt keeps, read back through the same rules. `nil` for an attempt that pays an order there already is |
| `Snapshot.dump/1` | the plain data that is stored |
| `Snapshot.total/1` | what the buyer pays |

## What must stay true

1. Every amount is a whole number of the smallest unit of `currency`. The sums are in the moduledoc, and
   `test/mishka_commerce/carts/snapshot_test.exs` holds them.
2. A code on the whole cart is shared out over the lines, since the tax and a refund are of a line.
3. A new field has a default or is optional: attempts that are stored already are read through the new shape.
4. It names a buyer and an address, so it is `sensitive?` on the row and is in no log, telemetry or job.
5. `customer_id` says that the shop knows who it is, and is never looked up by a typed email. `credit_minor` needs it (ADR
   [0033](../adr/0033-an-order-takes-only-what-is-its-own.md)).
6. A delivery that is not known to be settled is refused: an estimate, one that still `depends_on` something, a key of no known kind, or
   one that is sent and has no address. Pickup needs none.
7. What has to be sent has a delivery. A line is `delivered` unless its cart says it is not, and with no delivery nothing is asked for one.
8. What is off is what `discounts` takes off, for these lines and in this currency.
9. A plugin's own data goes into `custom`, whose names are kept as they were given.
