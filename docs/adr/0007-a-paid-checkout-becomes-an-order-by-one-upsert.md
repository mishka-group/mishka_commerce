# A paid checkout becomes an order through one upsert action keyed by the cart

The provider's webhook and the buyer's return can both say "paid", in any order, more than once. Both
call the same action, `Order.:place_from_cart`, which is an upsert on `[:site_id, :cart_id]`, locks
the cart, and returns the order that exists when the cart is already `ordered`. Everything an order
causes at once (lines, discount uses, credit spend, holds, the number, the day totals) is in that one
transaction; everything that may be slow or may fail (emails, webhooks out, plugin fulfilment,
notices) is queued after commit.

## Considered options

- Place only from the webhook, and let the return page wait. Refused: a late webhook leaves a buyer
  who paid looking at "no order yet".
- Dedup by the provider's event id alone. Refused: the return is not an event.
