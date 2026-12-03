Page: One cart: one cart: what is in it and why it stopped
---
Part of #8, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner or the support team opens one left cart to see what was in it, how far the buyer got, a guess at why they stopped, and what already happened. From here they send a reminder, send it with a code, make the cart an order, copy a link back to it, or delete it. Other shop platforms show a left checkout as a read-only record; here it is the place to win it back.

## Where it sits
- Menu: none of its own; it lights "Abandoned carts" under "Orders".
- Route: `/admin/dashboard/commerce/carts/:id`.
- Breadcrumb: "Commerce" (#23), "Abandoned carts" (#40), then the buyer's name, or "Not found".
- Opens it: a row of #40, a left cart on One customer (#49), "On a phone: selling" (#65).
- Opens from it: a cart line opens One product (#30); a known buyer opens One customer (#49); "Open the orders" in the toast after "Make it an order" opens #26; "Start one in Discounts" sends to #51.
- Permission: `admin:dashboard:commerce:order`.

## What it holds
Head: title "Cart of <name>" or "Cart of a visitor"; under it "<worth> in N lines, left <ago> on <store host>." Chips: the state pill, "Stopped at: <Cart, Shipping or Payment>", the store name in All stores.

1. A step strip of four: Cart ("N lines"), Details (the email, "typed", or "no email given"), Delivery ("<price> shown", "free" or "not reached"), Payment ("paid", "opened, not paid" or "not reached"). Steps passed are green with a check, the step where they stopped is amber, the rest grey.
2. Card "In the cart": "With what is on the shelf right now. Press a line to open the product." One line per cart line: swatch, product name, variant label and SKU, a stock chip read now ("in stock", "N left" at 5 or fewer, "only N left" or "sold out now" when less than the cart holds), the line total and "qty × price". Under the lines: Items (sum), the delivery row named after the first rate of the store's home zone with its price, or "Free" when the items reach that rate's free-from amount, and "Would have paid" (items plus delivery).
3. Card "Why they may have left": "Read from what happened in the visit. A guess, not a fact." One row per signal that fits:
   - "Typed the code <code>, and it did not work": no discount has it. Button "Send a code".
   - "Saw <price> for the delivery": the cart is <amount> under free delivery.
   - "Stopped at the payment": on a phone with the minutes on the site, or "The address was typed. Nothing failed, they did not press Pay."
   - "<product> is short now": less on the shelf than the cart holds.
   - "Looked and left": never started the checkout.
   - None fits: "Nothing stands out. No failed code, no delivery price in the way."
4. Card "What happened", newest first: came back and paid; got the code (sent by you); opened the reminder; reminder sent (by you, or by the workflow "Cart was left"); left the site at a step after N minutes; tried a code that does not exist; typed the email and the address; put N items in the cart, with where they came from.
5. Side card "The buyer": avatar and name. A known customer is a link to #49 with "<email> · a customer since <date>"; else "Not a customer yet" or "Left before typing an email". Facts: Device, Came from, Time on the site, Language, Takes emails ("Yes, agreed at the checkout" or "No email"), and Store credit when the buyer has some ("<amount>, comes off at the checkout").
6. Side card "Win it back": one line of advice (none sent yet; one went out and the usual next step; already won back; no email), buttons "Send the reminder" (or "Send the reminder again"), "Send it with a code", "Copy the link to this cart", and "The code <code> was sent with the cart." once a code went.
7. Plugin point `commerce:cart:side`: a card of its own, such as a chat with the buyer.
8. Side card "Remove it": "The cart and the email in it are deleted. It is deleted by itself after 30 days." Button "Delete this cart".

## Tabs and filters
None. The page shows one cart.

## Forms
**Make it an order** (standard form in a drawer; submit "Create the order"). Sub: "For <email> in <store>: <qty × line, …>. It gets the next number and shows in Orders like any order. With the email on, this cannot be taken back."

| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Paid by | select | yes | Send a payment link (default), Bank transfer, mark as paid later, Cash, it is paid. |
| Delivery | choice cards | yes | Ship it ("Uses the rates of the store", default), Handed over ("Nothing to ship"). |
| Email the buyer | toggle | no | On. "With the payment link or the receipt." |

Save makes an order with every line of the cart (the same action as New order on #26), marks the cart won back, links the order to the cart. Toast: "The cart of <email> is an order now, and the buyer got the email. It counts as won back." (without the email part when off), a link "Open the orders". Undo, which removes the order and puts the cart back, comes only when "Email the buyer" is off.

**Send a code with the reminder** (standard form in a drawer; submit "Send"). Sub: "To <email>, with the link back to the cart. This cannot be taken back."

| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Code | select | yes | The codes active in this store, as "<code>, <what it gives>". "Only codes that work at the checkout right now." |

Save sends the reminder with the code and marks the cart reminded. Toast "<code> went to <email> with the cart." with no Undo.

"Ask Automation" offers "Write the reminder for this cart" (names what is in the cart, in the buyer's language; the result is a draft of the reminder, you send it). Export of this cart: Email, Lines, Worth, Stopped at, What happened, Device, Came from.

## Actions
- Send the reminder: confirm "Send a reminder to <email>?", "One email with what is in the cart and a link back to it, in the language they shopped in. This cannot be taken back." Button "Send". Toast "A reminder went to <email> in <language>." with no Undo.
- Send it with a code: opens the code form; with no active code: "No code works at the checkout right now. Start one in Discounts first."
- Make it an order: opens the form.
- Copy the link to this cart: toast "<store host>/cart/<id> is copied. Whoever opens it gets this cart."
- Delete this cart: confirm "Delete this cart?", "The cart of <email> and the email in it are removed. No reminder goes out any more." Button "Delete" (red). Toast "The cart is deleted." with Undo.
- Refusals, each a short notice and nothing else: a visitor with no email ("This visitor gave no email. Nothing can be sent."; "Make it an order" says to use New order on Orders and type the buyer in); a cart already won ("This cart was won back already.", "This cart is an order already. It is in Orders."); a line short on the shelf ("<product> is short on the shelf. Fix the stock first, …").
- Plugin point `commerce:cart:actions`: a button of its own in the action bar.
- Permissions: `...:order` for all; "Make it an order" also creates an order under the same area.

## States
- Loading: skeleton strip and cards.
- Not found: "This cart is gone. It was deleted, it became an order, or it belongs to a store you are not looking at." Link "Back to the carts".
- Pills: No reminder yet, Reminder sent, No email, Won back (the same words as #40).
- All stores: the store chip in the head; money in the cart's own currency.

## Live
- `commerce:<store>:carts`: a reminder sent by the workflow, an opened email or a win adds its line to "What happened" and changes the pill.
- `commerce:<store>:stock`: the stock chips and the "short now" reason follow the shelf.

## Rules
1. Nothing is sent to a cart without an email or to one already won back.
2. No reminder, code or order while a line is short on the shelf.
3. A code offered is one active in the cart's store at that moment.
4. "Make it an order" takes every line at the cart's prices, gives the next order number of the store and counts the cart as won back.
5. Delivery shown is the first rate of the home zone; it is free when the items reach that rate's free-from amount.
6. "Why they may have left" is a guess from the visit and changes nothing.
7. A cart is deleted with its email after 30 days, or at once by "Delete this cart".
8. The cart link gives the cart to whoever opens it.
9. An action that sends money, an email or buys a label has one confirm and no Undo. "Make it an order" keeps Undo only when no email goes out.

## Data
- Reads: `Cart`, `CartLine` with `Variant` and `Product`, `StockLevel` (available now), `CartReminder` and `OrderEvent` for "What happened", `Customer` and `StoreCredit` (balance), `Discount` (active codes), `ShippingRate` (first rate, free-from amount).
- Writes: `CartReminder` create, `Cart` update (state, offer, deleted), `Order` and `OrderLine` create through the New order action of #26.
- Aggregates: none shown beyond sums of the lines.

## How to build it
- Shape: custom detail template made of gervaz parts; the two forms are gervaz standard forms in a drawer. A read mode of a form (#19) can draw the side facts.
- One read loads the cart with lines, variants, stock, reminders and the customer; the reasons are computed from it in memory.
- Installer events: `commerce:cart:actions` and `commerce:cart:side` (a plugin gets the cart and the actor, returns a button or a card); the order made fires the same events as New order on #26; reminders go through the same job as #40.
- Copy link: a signed link to the store's cart page (a kit component on a CMS page, not a LiveView).
- Payment link, bank transfer and cash need the payment kinds of #21.
- Tests: each reason appears only for its case; stock chip thresholds; refusals for no email, won and short stock; code list only active codes; make it an order with each "Paid by" and both deliveries; Undo removes the order only with the email off; no Undo after a reminder or a code; delete and the 30-day job; not found for another store; live line on a reminder.

## Depends on
- #8; #9 for the order; #10 for the rates; #12 for codes and store credit.
- Pages: #40, #26, #30, #49, #51.
- #21 (payment link, bank transfer, cash), #22 ("Ask Automation").

## Decisions taken in the design
- The page guesses why a buyer left and says it is a guess.
- A reminder is refused while a line is short, so a buyer is never sent to a product they cannot buy.
- "Make it an order" has three ways to pay and two ways to deliver.
- The delivery price shown is the first rate of the home zone, not a full quote.
- A cart can be deleted by hand before its 30 days.
- Open: the cart link has no end date and no token rule; decide how long it works and who it may serve.
- "Make it an order" with the email on has no Undo; with it off, Undo removes the order and puts the cart back.

## Done when
- [ ] The step strip, lines, stock chips and totals match the cart.
- [ ] Each "why" row appears only for its case.
- [ ] Reminder, code and order are refused for no email, won back and short stock, with the right words.
- [ ] "Make it an order" creates the order and #40 counts it as won back.
- [ ] "Delete this cart" removes the cart and its email.
- [ ] A cart of another store shows the not-found state.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
