# The pages Orders and One order (lane 5.2)

To work here, start with [the guide of the area](../agents/orders.md).

The list (#26), One order (#27), and what a seller does to an order there.

## Done

- **Orders**: eight tabs with their counts, search, filters, tiles, ready views, sums, many at once (packed with Undo, packing slips),
  and New order for a buyer who did not order on the site.
- **One order**: one main button for the next step, one banner for what waits most, the bill and what the store keeps, history, notes that
  tell the person they name, documents, buyer, address, risk and tax.
- **Money**: refund, cancel and refund, a payment link, "the money came", "let it go on", and money that came for a cancelled order with Give it back.
- **A change** of the lines, the delivery or the address, priced before it is done, whose money goes back or is asked for.
- **By itself**: an order nobody pays ends after the days the store set, and one whose payment is very risky is held.
- **Eight places** for plugins, and a kind of its own for the papers of an order, `MishkaCommerce.Plugin.OrderDocument`, with case and example.
- The orders on One customer and One product, and the links from the steps of Order flow.

## What the next lanes call

| Lane | Call |
|---|---|
| fulfilment (6.1) | the card Delivery of One order is its place; `Orders.reached/3`; `PackingSlipController.path/1` |
| returns (6.2) | `MishkaCommerce.give_order_money_back/4` with a press id of its own; the banner "too much money" says what a buyer is owed |
| emails (5.3) | the link of `Orders.Paying.link/3`; the history line of a named note; `commerce:order:changed` |
| numbers (7.x) | `Orders.Counts`, `Orders.Sold`, both without tests |

## Different from the issue

- On All stores each currency has its own sum, where the issue adds them up in dollars (ADR 0038).
- "Paid by" of New order has the store's own ways to be paid by hand, a payment link, and later. There is no way called "cash".
- Packing slips are a page to print, not a PDF.
- A person is named in a note by their name without spaces or by the first part of their email: the CMS has no user names.
- A discount given by hand is not in New order: it has to be a part of `Offers.Applied` first (`TODO.md`).

## Files for agents

`docs/agents/orders.md`, ADR 0037 and 0038, `usage-rules/places.md`, `usage-rules/kinds.md`.
