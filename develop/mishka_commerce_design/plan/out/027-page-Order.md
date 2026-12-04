Page: One order: one order from payment to the door, and everything that can be done to it
---
Part of #9, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner, a shop manager, a packer or the support team opens one order to see where it is and to do the next thing: pack, ship, mark delivered, refund, change the order before it is packed, answer a payment risk or a dispute, approve a return, read and send its documents, and leave a note for a colleague. Every one of these is done here, with one main button that is always the next step.

## Where it sits
- Menu: none of its own; it lights "Orders".
- Route: `/admin/dashboard/commerce/orders/:id`.
- Breadcrumb: "Commerce" (opens #23), "Orders" (opens #26), the order number.
- Opens it: a row of #26, a line of the stream of #24, a row of the live orders of #23, an order of #49, a line of #53, the search of the top bar.
- Opens from it: the customer card opens #49 (drawer first, then "Open the customer"); a line of the items opens #30 or #26 filtered by the product; "Follow the parcel" opens #45; the return banner opens #47; "Live" opens #24 on this order; "The provider" opens #36; "Tax of the store" opens #37; "The setting" of the risk hold opens #55; the steps button opens #28; "All test orders" opens #26 on the test view.
- Permission: `admin:dashboard:commerce:order` shows the page.

## What it holds
1. Head: "Order <number>", the payment pill, the delivery pill, a "Test order" chip, the store name on All stores. Sub line: buyer, items, total, "placed 2h ago on <host>".
2. Action bar: Import / Export, Ask Automation, the plugin point `commerce:order:actions` ("a button of its own"), Live, Packing slip, Refund (red), and the main button (see Actions).
3. Test banner, only on a test order: it was paid in the test mode of the provider, no money moved, it counts in no number, holds no stock; link "All test orders".
4. One banner for the thing that waits most, in this order: dispute answered, dispute open, return asked, return on its way back, held for a high risk, money still to pay after a change, on hold, awaiting payment, payment failed, cash on delivery, refunded. Each has its words and at most two buttons (see Actions); a return adds "Open the return".
5. Steps strip: the steps of the store's flow (#28) left to right, each with icon, name (a rename on #28 shows here), a detail ("Card, $84.00", "on hold", "arrives in 2 days", "not yet"), a puzzle mark for a plugin step and a count of the workflows that start there. Done steps are green, the current one pulses (amber when it waits, red when the payment failed). Pressing a step opens a drawer: its state, its workflows, "Add a workflow on Order flow". The plugin point `commerce:order:steps` and a button to change the steps.
   - Pickup at the shop drops "Shipped"; "Packed" reads "Ready" and "Delivered" reads "Handed over".
6. Card "Items": "N lines, M items, weight. Press a line for its stock.", the coupon chip, "Change this order". One row per line: swatch, name (and its name in the store's own script), variant, SKU, a line pill (Sent, Handed over, Packed, Ready, Sold out, To pack, Not shipped, Kept for 3 days, Given back), line total, "qty x price". Under them two columns:
   - What the buyer paid: Items, the coupon or "Replacement, no charge", the delivery way (or "Free"), Tax (rate, included in prices or added, or none when sent abroad), Total, Refunded, "Still to pay, the link is sent".
   - What the store keeps: Came in, provider fee (percent plus fixed, none when paid by hand), Mishka Cloud fee (only on Cloud), Tax to hand on, The store keeps; with a note (self-hosted: no fee to Mishka; Cloud fee only on payments it moves; test money).
7. Card "Delivery": the way and promised time, price or free, weight, the carrier. One block per parcel ("Parcel 1 of 2"): items, tracking number with copy, pill, a progress bar, where it is, "Follow the parcel" (a drawer of the tracking events, then #45). Or a wait box: to pack, still to send, nothing is packed, nothing ships yet, sent back, ready at the shop, handed over.
8. The plugin point `commerce:order:main` (sample: the Gift notes plugin shows the note and "Print the card").
9. Card "What happened": the timeline, newest first, each line with a dot, words, detail, time, and the plugin that wrote it. The plugin point `commerce:order:timeline`.
10. Card "Documents": the invoice and one numbered credit note per refund, each with amount, Open (a drawer with number, date, for, from, total or what goes back, tax or why, and "Download the PDF") and "Send again". The plugin point `commerce:order:documents` (a customs paper, a delivery note). Empty: "The invoice is made when the order is paid.", "Nothing was paid, so there is no invoice.", "A test order gets no invoice and no credit note."
11. Card "Notes": staff notes with author and time, and who was told. Empty: "No note yet. Notes are only for your team, the buyer never sees them. Write @ and a name in a note to tell a CMS user."
12. Side: card "Customer" (avatar, name, email, orders and spent, customer since, ordered in); card "Ship to" (address, chips: inside the country, abroad with customs papers, picks it up at the shop; Edit); the plugin point `commerce:order:side` (sample: Shipping label of Parcel labels); card "Payment" (paid with and the last four digits, through, reference, state; the risk box; the plugin point `commerce:order:risk`; a note that the store is paid with its own keys); card "Tax" (rate, amount, prices include or add tax, decided by the buyer's place; a note that the rate comes from the provider's tax service).

## Tabs and filters
None. The order is the choice, from the URL.

## Forms
All in a drawer, standard mode.

**Ship <number>** (submit "Mark as shipped")
| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Carrier | select | yes | The store's carrier first, then DHL Express, UPS, FedEx, Other. |
| Tracking number | text | yes | Filled by a bought label; else "type the number of the carrier". |
| What is in the parcel | choice cards | no | Everything (that is left), or Only what is in stock (the rest ships later). |
| Email the tracking link | toggle | no | On, in the language of the order. |
Moves the order to On its way, or Partly shipped. Toast "<number> is on its way. <carrier> <number>, the buyer has the link." with no Undo; with the email off the toast leaves out the link and has Undo.

**Refund <number>** (submit "Refund"). Sub: back the way it came through the provider, or by hand for cash, bank and cash on delivery. "A refund cannot be taken back."
| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Amount | money | yes | From the smallest unit to what is left; whole amounts for a currency with no decimals, else two decimals. Help names what was refunded before. |
| Reason | select | no | The buyer asked, The items came back (default with a return), Arrived broken, Could not be shipped, Something else. |
| Put the items back in stock | toggle | no | Only when they came back fit to sell. Replaced by a note when nothing was shipped. |
| Email the buyer | toggle | no | A refund receipt with the credit note. |
The form is the only confirm. Writes the refund, a credit note, the payment state (Refunded or Partly refunded) and the return state. Toast "<amount> refunded. ... A refund cannot be taken back. A new charge is a new order." with no Undo.

**Change <number>** (submit "Save the change"). Sub: quantities, lines, delivery and address in one go; the difference shows before saving. "A change that emails the buyer or moves money cannot be taken back."
| Field | Kind | Required | Rule or help |
|---|---|---|---|
| One quantity per line | number 0 to qty plus stock left, whole | yes | 0 takes the line away. "An order needs at least one item. To give all of it back, refund the order." |
| Add a product | select | no | Live variants in stock not in the order yet. |
| How many of it | number 1 to 99 | no | Shown when a product is chosen. "Only N in stock." |
| Delivery | select | no | The rates of the store for that country, plus pickup where allowed. |
| Street and number, City, Postal code | text 80, 40, 12 | street and city yes | Hidden for pickup. The country stays: it set the tax and the rates. |
| (difference) | info | | New total with items, delivery, tax; what happens to the money. |
| Tell the buyer | toggle | no | An email with the changed order. |
The totals are worked out as at checkout (coupon, free delivery threshold, tax, fees). More to pay: a payment link by the CMS mailer and the banner "still to pay". Less: the difference goes back through the provider (or by hand) with a credit note. Stock follows. Toast with Undo only when no email goes out and no money moves; with a refund it adds "A refund cannot be taken back. A new charge is a new order.", with only an email "The email cannot be taken back: change the order again if something is wrong."

**Ship to** (submit "Save the address"), when a change is no longer allowed but the parcel has not left: Name (60, required), Street and number (80, required), City (40, required), State or region (40), Postal code (12), Country (locked). "Changing the address after checkout does not change the shipping price or the tax."

**Add a note** (submit "Add the note"): Note, text area up to 400, required; help lists the store's people as `@handle`; "No CMS user of this store is called @x." Toast names who got it in the notification centre.

**Answer the dispute** (submit "Send the answer"): Send the proof of delivery (toggle, on), Send the emails with the buyer (toggle, on), Your words to the bank (text area, required, filled with a draft). Toast: a decision takes up to 60 days and the money stays held.

## Actions
- Main button, one at a time: Mark as packed (to ship), Release the hold (on hold), Ship order or Ship the rest (packed, partly shipped), Mark as delivered (shipped; confirm "Mark <number> as delivered?"), Ready for pickup (confirm "Tell <name> that <number> is ready?", "<name> gets an email by the CMS mailer with the place and the opening hours of the shop. This cannot be taken back.", no Undo) and Handed over (pickup, with Undo), "Held for a risk check" (a toast that says where to answer). None for pending, failed, disputed, refunded or canceled. Permission `delivery`.
- Mark as packed (no label is bought), Release the hold and Mark as delivered are plain steps: each toast has Undo. An Undo takes back only its own step: when the order moved on since (for example it was shipped or refunded), it leaves the order as it is and says so.
- Refund: only when paid or partly refunded, money left, not a test. Permission `refund`.
- Packing slip: a PDF; no prices on a gift order.
- Change this order: allowed until packed. Otherwise a toast says why: test order, free replacement, closed, disputed, partly refunded, packed or shipped (then "Open Returns").
- Banner buttons: Answer the dispute; Approve the return / Decline (a form with a reason the buyer reads, needed, up to 300 characters, ending "This cannot be taken back."; no Undo, as the buyer gets the reason by email); Refund now (return on its way back); It is fine, release / Cancel and refund (risk); Mark as paid / Send the link again (still to pay); Release the hold / Ship what is ready; Mark as paid (confirm: only when the money is on the bank account) / Send a reminder (pending); Send a payment link (failed, works 24 hours).
- Risk: "It is fine" (with Undo) and "Cancel and refund" (confirm "Cancel <number> and refund <amount>?": everything back through the provider, items for sale again, the buyer emailed by the CMS mailer, a credit note, "This cannot be taken back."; toast "... A refund cannot be taken back. A new charge is a new order." with no Undo).
- Label card (plugin): Buy and print the label (confirm "Buy the label for <cost>?" with the carrier, weight and tracking number, ending "This cannot be taken back."; no Undo), Print the label again.
- Documents: Open, Send again, Download the PDF.
- Ask Automation: "Draft a reply to the buyer" (a draft in Email) and "Sum up this order for a colleague" (a staff note).
- Import / Export (#3): Order number, Placed, Customer, Lines, Totals, Payment, Risk level, Delivery, Invoice, Credit notes, What happened, Notes.

## States
- Loading: skeleton cards; the side cards load on their own.
- Not found or of another store: the order of another store never opens inside one store; the page says it is not found.
- Payment and delivery pills as in #26; risk: Low risk, Look at it, High risk, No risk level.
- Store admin: only orders of the store. All stores: a store chip in the head; every action acts in the order's store.

## Live
- `commerce:<store>:orders`: pills, steps, banner, timeline and main button move when the order changes elsewhere.
- `commerce:<store>:returns`: the return banner. `commerce:<store>:payments`: payment state, dispute, refund. `commerce:<store>:plugins`: plugin cards and steps.

## Rules
1. An order can change until it is packed; after that only a return. A disputed, partly refunded, closed, free or test order never changes.
2. A refund is at most the paid amount minus earlier refunds and money still owed; it cannot be taken back. A new charge is a new order.
3. A full refund of an order never shipped gives the held units back to "to sell"; a part refund keeps them held.
4. Each refund makes one numbered credit note from the invoice number; invoice numbers of a store run on with no gap.
5. A high-risk payment is held before packing while the store's hold setting is on; no label is bought before it is answered.
6. Cash, bank transfer and cash on delivery pay no provider fee and no Mishka Cloud fee.
7. The address country is fixed after checkout.
8. A test order has no invoice, no stock, no label and counts in no number.
9. The order keeps the name and price of the day it was placed.
10. A note is staff only; a named `@handle` must be a CMS user of the store.
11. An action that sends money, an email or buys a label has one confirm and no Undo. A change of the order keeps Undo only when it emails nobody and moves no money.

## Data
- Reads: `Order`, `OrderLine`, `OrderEvent`, `FlowStep`, `Customer`, `Address`, `Shipment`, `ShipmentLine`, `Return`, `StockLevel`, `StoreProfile`; payment, risk, dispute, refunds, fee and reference from `mishka_pay`; tax amounts from `mishka_pay`.
- Writes: `Order` (states, lines, address, amounts), `OrderLine`, `OrderEvent` (a staff note is an event of kind note), `Shipment`, `Return` state, `StockMove`; refunds and dispute answers through `mishka_pay`.
- Aggregates: the customer's orders and spent from one aggregate shared with #48.

## How to build it
- Custom detail template of gervaz parts; lines and payments as small gervaz tables; all forms gervaz `:standard` in a drawer (read mode waits for #19).
- One read of the order with lines, customer, address, shipment and return; the payment and risk from `mishka_pay` async; the timeline from `MishkaCmsCore.Activity.RecordEntry`, async.
- Mails by `MishkaCmsCore.Mail` with `about: {Order, id}`; notes call `MishkaCmsCore.Notify.deliver/2` for each named user.
- Installer events: `commerce:order:actions`, `commerce:order:steps`, `commerce:order:main`, `commerce:order:timeline`, `commerce:order:documents`, `commerce:order:side`, `commerce:order:risk` (each gets the order and returns its piece); `commerce:order:before_change`, `commerce:order:before_refund`, `commerce:order:before_step` (read, may refuse with a reason); `commerce:order:refunded`, `commerce:order:changed`, `commerce:order:step_done` (notices).
- Automation: step types "refund an order", "hold an order", "add a note"; triggers on every step.
- Tests: the main button per state; change before and after packing; dearer change sends a link, cheaper refunds in the sandbox; refund limits and decimals; stock back on full refund of an unshipped order; credit note numbers; risk hold and release; dispute answer; pickup steps; test order shows no money; mention of an unknown user; store isolation.

## Depends on
- #9; #10 (shipments, labels), #11 (returns, refunds), #6 (payments).
- Pages: #26, #28, #30, #36, #37, #45, #47, #49, #55, #24.
- #19 (read mode), #21 (offline payments), #22 (Ask Automation), #20 (mail attachments for documents).

## Decisions taken in the design
- One main button, always the next step; one banner, the thing that waits most.
- Change this order is one form for lines, delivery and address, and stops at packing.
- A dearer change sends a payment link, a cheaper one refunds with a credit note.
- Pickup at the shop replaces Shipped with Ready and Handed over.
- "What the store keeps" shows fees and tax beside what the buyer paid.
- The address form is a fallback; when a change is allowed, Edit opens the change form.
- Open: the permission of answering a dispute (`payment` or `refund`).
- Open: staff notes are kept as `OrderEvent` of kind note; stage #9 names a separate Note resource.

## Done when
- [ ] Every state shows the right banner and main button, and the button does its step.
- [ ] Change this order works until packed, shows the difference and charges or refunds it.
- [ ] Refund respects its limit, makes a credit note and moves stock as the rules say.
- [ ] A high-risk payment is held and can be released or canceled and refunded.
- [ ] The steps follow the store's flow, renames and plugin steps included.
- [ ] Notes tell the named CMS users; the timeline shows every change.
- [ ] A test order shows its banner, no documents and changes no number.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
