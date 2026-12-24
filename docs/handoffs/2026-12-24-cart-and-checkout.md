# The cart, the checkout, paying and the thanks (lane 5.1)

To work here, start with [the guide of the area](../agents/carts.md).

## Done

- **Cart**: from a card, a product with options or a browser with no script; units, taking out, a code; the icon with its count; for a guest and
  for an account, and moved once at sign-in.
- **Checkout** on one page: contact, address with the fields of its country, delivery or pickup, tax, sum, news, terms and the pages of rules, way
  to pay. What is typed is kept as it is typed.
- **Paying** by hand, at once for a sum of zero, or on the page of a provider, once however often it is pressed.
- **Thanks** that know the buyer by their session, and wait for a payment that is not told yet.
- Three questions and notices for plugins: `commerce:cart:before_add`, `commerce:checkout:before_start`, `commerce:checkout:paid`.
- The check of the site names a block of buying that a seller took off.

## What the next lanes call

The table at the end of the guide.

## Different from the issue and the plan

- An account's cart is kept by its user and not by its customer: who signs in is a customer only once they order.
- A page of buying a seller took a block off goes on selling, and the check of the site says what lacks: they may have a block of their own there.
- The page of the thanks holds a note and the lines of the order. The whole order is behind its link and the one of the email.
- No other tab is told of a press. Its next press answers what is true (ADR 0070).
- Store credit and the tax number of a company are not asked at the checkout (`TODO.md`).
