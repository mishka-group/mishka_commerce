Stage C4: cart and checkout (cart, checkout, left carts and reminders)
---
Part of #1. Needs #5, #6, #7. Pages: #40, #41. What every page shares: #3.

## Goal
A visitor fills a cart and pays; a cart that is left can be won back.

## Steps
- [ ] Resources: `Cart`, `CartLine`, `CartReminder`, with a hold on stock only at checkout.
- [ ] Checkout through mishka_pay (hosted or embedded): delivery choice from the zones, discounts, tax by the provider, the buyer's language.
- [ ] A paid checkout becomes an order exactly once (webhook and return can both arrive).
- [ ] Left carts: the list, one cart with why it stopped, "make it an order", and the reminder rule (first after 1 hour, 4 hours or a day; a second with or without a code; only to buyers who agreed to email; stop after two).
- [ ] Events: `commerce:cart:before_add`, `commerce:checkout:before_start`, `commerce:checkout:paid`, `commerce:cart:left`, `commerce:carts:recovery`.
- [ ] Triggers for Mishka Automation: a cart is left, a checkout is paid.

## Done when
- [ ] A buyer pays in the sandbox and one order exists, also when the webhook arrives twice (truth test).
- [ ] A reminder is never sent to a buyer who did not agree to email (test).
- [ ] A plugin changes a cart line price through `commerce:cart:before_add`.
