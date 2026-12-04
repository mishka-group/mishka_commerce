Page: On a phone: selling: live view, hand-over, returns, carts
---
Part of #17, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The selling day in the hand: the owner glances at who is on the shop now and what just happened, hands the packed parcels to the courier with ticks and one button, answers a return with the buyer's words and photos in front of them, and reminds the buyers who left a cart. Each screen is a big page at a narrow width; the rules and data are those of the big page, and this issue says only how it becomes narrow. The frame (bottom bar, "More", header, bell) is the one of #64.

## Where it sits
- Menu: the phone frame of #64. Live view hangs under the Overview tab; Fulfilment, Returns and Carts are chips under the Orders tab.
- Route: no route of its own. Each screen is the route of its big page under `/admin/dashboard/commerce/`, below 980 px wide.
- Screens and the big page each stands for: Live view (#24), Fulfilment (#44), Returns (#46), One return (#47), Carts (#40), One cart (#41), More (the menu of #64).
- Opens from: "Returns" or "Carts" on #64 (#3), a return or the carts in "Needs a look" of #64, the chips under Orders.
- Opens from it: an order line of the live stream, a parcel card and the order link of a return go on with One order on #64; "Pick" or "Pack <No> first" goes on with Packing on #64; "Follow the parcel" toasts link One shipment (#45); "More" entries go to the phone page that holds their screen.
- Permission: each screen has the permission of its big page (`order`, `delivery`, `return`, `refund` for the refund step).

## What it holds
1. Live view (#24). Chips by kind: All, Orders, Money, Parcels, Stock. A dark card "On the shop now" with a "live" or "paused" mark (the Live / Paused switch of #3), the visitors now, "N open carts" and "N at the checkout", one bar per minute for the last 30 minutes (tooltip "N min ago: N orders"), and "<amount> in N orders, the last 30 min". Lane tiles with counts (To pick with the warehouse plugin, To pack, Packed, On its way, and Delivered without it); a press opens Fulfilment on that lane. A row "Rings" with three chips: Failed payment, Low stock, Every order. "What just happened": the count of lines of the last 10 minutes and the newest four lines (kind tag, age, amount, text); empty: "Nothing of this kind yet", "A new line lands here by itself. Older ones are in Activity of the CMS."
2. Fulfilment (#44). Lane chips with counts: To pick (warehouse plugin on), To pack, Packed, On its way, On hold. The first four cards, oldest first: order number, age ("paid", "ordered" or "waits since"), total, buyer, and a second line (carrier, weight and items; carrier and tracking on its way; the hold reason on hold); the store in All stores; a paid order older than two days shows its age in red. On Packed and On its way each card has a tick box (Packed starts ticked, On its way starts unticked). Empty: "Nothing in this lane" or "Nothing is on hold" with a line on how orders arrive.
3. Returns (#46). Chips: To answer N, On the way back N, To settle N, Closed. The first four cards: item tile, item name, amount, buyer and reason category (store in All stores), the state pill, "Wants <money back, another one, store credit>", age. A line at the foot with the return rule of the store: the days after delivery and who pays the postage back, or "This install takes no returns." Empty: "No return waits for an answer", "A buyer asks from the order page of the shop. It lands here and rings the bell."
4. One return (#47). Item tile, name, "N pieces of N items", amount; a four-step bar: Asked, Approved (or Declined), Came back, Refunded (or Replaced, or Store credit). The buyer card: avatar, name, reason and when asked, state pill, the buyer's own words, up to three photos ("N photos from the buyer"). Two facts: "Day N of <days>" (inside the return time, counted from the delivery, or "After the return time: it is your call"), and what they want with how it is paid back and whether postage comes off. A link "Order <No>, <total>".
5. Carts (#40). Chips: To remind N, Reminded N, No email N, Won back N. Two tiles: "Open carts now" (value, in N carts) and "Won back, 30 days" (value, N carts came back). The first three cards: avatar (a "?" for a visitor), name or "A visitor", value, first line and "and N more", state pill, "Stopped at <cart, shipping, payment>", "left <age>". Empty: "Nobody to remind" or "No cart here".
6. One cart (#41). A dark card: "In the cart", when it was left (or "came back and paid"), the value, who and on which device, a four-step bar Cart, Delivery, Payment, Paid. "Why they left": the count and up to two reasons, each with a tone tile (a code that did not work; the delivery price and how far the cart is from free delivery; stopped at the payment; a line short on the shelf now; looked and left). "What is in it": the item count and up to three lines with quantity, "only N left to sell" in red when short, and the line total.
7. The action bar at the thumb (below each screen that has a next step), one wide button and a line under it; One return also has "Decline" beside it.
8. Under the phones on the page: the six rules of selling on a phone and the list of the six phone pages.

## Tabs and filters
- Live view: kind chips (All, Orders, Money, Parcels, Stock).
- Fulfilment: lane chips. Returns: state chips. Carts: state chips.
- Each phone screen keeps its own chip. The default is the first chip with rows (Fulfilment: Packed, then To pack, then On its way).

## Forms
- Decline a return: a confirm sheet with one required field "Reason, the buyer reads it" (up to 300 characters, a plain error over it; placeholder "Such as: the 30 days are over"). The buyer gets an email with the reason; the sheet ends with "This cannot be taken back."
- Export (#3), export only: "what the four phones show", columns Kind, Number, Buyer, What, Worth, State.

## Actions
- A "Rings" chip: switches whether that kind rings this person's devices, the same setting as "What rings the bell" on #24, sent by the notification centre of the CMS. Toast says it rings now or no longer rings (it still shows in the stream).
- Fulfilment, To pick or To pack: "Pick <No> first" or "Pack <No> first", opening Packing on #64 for the oldest paid order.
- Packed: "Hand N parcels to <carrier>" (or "the couriers"), on the ticked parcels: moves them to On its way; each buyer gets the tracking link when the send rule is on. With the rule on it asks "Hand over N parcels?", "They are marked as shipped and each buyer gets the tracking link by email. This cannot be taken back." and the toast has no Undo; with it off, no confirm, no word about email, and the toast "N parcels handed over." has Undo. A pickup order in the lane is not ticked or handed to a courier: its line reads "Ready for pickup · pickup at the shop". Nothing ticked: "Tick the parcels the courier takes."
- On its way: "Mark N parcels delivered" on the ticked ones, for a missing courier scan. Toast with Undo.
- One return, by state: "Approve" (the buyer gets the return label; toast with Undo); "It came back" (confirm; the item goes back on the shelf, or is written off in Stock when damaged or faulty; toast with Undo); "Refund <amount>" (confirm "Refund <amount>?": back the way it was paid, a credit note, an email to the buyer by the CMS mailer, "This cannot be taken back."; toast "<amount> is on its way back to <name>. A refund cannot be taken back. A new charge is a new order." with no Undo) or "Send another one" (confirm; a free order linked to the original, waiting in Fulfilment; toast with Undo). The steps, their confirms and their sums are those of #47, run by the same code: a return that asked for store credit gives the credit with its own confirm and no Undo, and a buyer who keeps the item or brings it to the shop gets no label.
- Decline: confirm with reason; toast "Declined. <Buyer> got your reason by email. A declined return cannot be taken back." with no Undo.
- Carts: "Remind N buyers", one email each in the language they shopped in; confirm "Send N reminders?" ending "Buyers who did not agree to emails are skipped. This cannot be taken back."; toast "N reminders sent." with no Undo.
- One cart: "Send the reminder" (confirm "Send a reminder to <name>?", "One email with what is in the cart and a link back to it, in the language they shopped in. This cannot be taken back."; toast "A reminder went to <name>." with no Undo); "Reminder sent" is greyed ("One reminder a cart. A second one is a rule on Rules."); "No email to write to" is greyed.
- An event line without an order: a toast with the line; older lines are in Activity of the CMS.

## States
- Loading: card skeletons inside the screen.
- Paused: the live mark says "paused" and nothing moves until Live is on again.
- Pills: return states of #46 (Needs your answer, Approved label sent, Approved to the shop, Back here to settle, Refunded, Store credit, Replaced, Declined), the same words as #47: a return settled with store credit never reads Refunded; cart states of #40 (No reminder yet, Reminder sent, No email, Won back).
- All stores: every card names its store; cart values in USD, other money in each store's currency.
- A greyed main button says why it does nothing.

## Live
- `commerce:<store>:orders`: the bars, the sales of 30 minutes, the lane tiles and chips, the order lines of the stream.
- `commerce:<store>:payments`: Money lines and failed payments.
- `commerce:<store>:stock`: Stock lines and the short note of a cart line.
- `commerce:<store>:returns`: return chips and cards.
- `commerce:<store>:carts`: open carts, at the checkout, cart chips and tiles.

## Rules
1. The phone makes the same changes as #24, #44, #46, #47, #40 and #41, with the same events, confirms and Undo or none.
2. Hand-over and "delivered" act only on ticked parcels.
3. A return is declined only with a reason the buyer reads.
4. A damaged or faulty item that comes back is written off, not put back on the shelf.
5. One reminder a cart; a cart without an email gets none.
6. The stream shows the last 10 minutes; older lines are in Activity.
7. A return is counted from the delivery day; after the return time the store may still approve it.
8. When the return rule puts the postage on the buyer, it comes off the refund unless the item was faulty or damaged.
9. An action that sends money, an email or buys a label has one confirm and no Undo. Decline emails the buyer, so it has none. Approve, "It came back", "Send another one", "delivered" and a hand-over with the email rule off keep their Undo.

## Data
- Reads, writes and aggregates: the same as #24, #44, #46, #47, #40 and #41; nothing is read only for the phone.
- The lane tiles and chips: the lane aggregate of Fulfilment (#44), the same numbers as #64.
- Open carts and "Won back, 30 days": the aggregate of #40.
- Return chips: the tab counts of #46.
- The stream: the event read of #24, last 10 minutes, newest first.
- "Rings": the per-person bell setting of #24.

## How to build it
- Lists are the gervaz tables of #44, #46 and #40 in their card shape; the chips are their tabs. The tick boxes of Fulfilment are the bulk selection of the table.
- Live view and One return, One cart are the custom templates of #24, #47 and #41 at a narrow width. Decline is a gervaz form as a sheet.
- No plugin point of its own; the "More" sheet carries `commerce:mobile:tabs` (#64).
- Tests at 390 px wide, acting like a person: each chip; hand two parcels with the email rule on (confirm, no Undo) and off (Undo); mark delivered; approve, receive (restock and write-off), refund and swap a return; decline without a reason is refused; remind all and one cart; greyed buttons say why; Rings chips change the setting of #24; paused stream; All stores names the store.

## Depends on
- #17; the stages of the pages it shows: #13, #10, #11, #8.
- Pages: #24, #44, #45, #46, #47, #40, #41, #57, #64.
- Needs: #19 (cards of a narrow table, a lanes template).

## Decisions taken in the design
- The live map stays on the big screen; the phone shows visitors, 30 minutes of sales, lanes and the newest four lines.
- Three "Rings" choices on the phone: Failed payment, Low stock, Every order.
- Lanes are chips and parcels are ticks; Packed starts all ticked.
- The return answer is one wide button with Decline beside it.
- A cart says why it was likely left, then offers one reminder.
- The tracking email at hand-over follows the "Sending" rule of the store on Rules (#57); the button line says when no email goes out.
- A late parcel is a paid order older than two days, shown in red on its card.
- Open: no plugin point and no "Ask Automation" button are drawn on these screens, though #3 lists Ask Automation for returns and carts.
- Open: the visitors and checkout counts need a source the stages do not name.

## Done when
- [ ] Each screen is reached and used at 390 px wide.
- [ ] Hand-over and "delivered" change the ticked parcels and show the same on Fulfilment.
- [ ] A return goes from asked to refunded or replaced on the phone, and Decline needs a reason.
- [ ] Remind asks once, sends one email a cart with no Undo, and the counts match Abandoned carts.
- [ ] The Rings chips and the big Live view show the same choice.
- [ ] A damaged or faulty return is written off in Stock, not put back on the shelf.
- [ ] No screen scrolls sideways and every control is at least 44 px.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
