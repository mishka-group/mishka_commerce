Page: One shipment: one parcel, followed to the door
---
Part of #10, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The packing and support team follow one parcel from the label to the door: where it is, every scan of the courier, what is in the box, where it goes, what the buyer sees. When something goes wrong they ask the courier for a trace, report a problem, or send the items again at no charge. It replaces the tracking pop-up and the separate shipping app of other shop platforms with one page.

## Where it sits
- Menu: none of its own; it lights "Fulfilment" under "Orders".
- Route: `/admin/dashboard/commerce/shipments/:id`.
- Breadcrumb: "Commerce" (#23), "Fulfilment" (#44), then the order number, or "Not found".
- Opens it: a parcel row of #44, "Follow the parcel" on One order (#27), a parcel on "On a phone: the day" (#64).
- Opens from it: "Open the order" opens #27; a line opens One product (#30); the buyer opens One customer (#49); "Email the buyer" opens a draft in Emails (#54); the toast after "Send the items again" opens #44.
- Permission: `admin:dashboard:commerce:delivery`.

## What it holds
Head: "Parcel of <order number>"; under it "<courier>, <service> · N lines, <weight> · to <city>, <country>". Chips: the parcel pill, the tracking number, the store in All stores.

1. A late banner, only when no scan came for a while: "No scan since <time>", "A parcel of <courier> is usually scanned every day. The buyer has not asked yet." Button "Ask the courier".
2. A dark route band:
   - A big word and value: "ARRIVES" and "In N days", "WAITS FOR THE COURIER" and "Pickup today, 16:00", "LATE" and "No new date yet", "DELIVERED" and when, "CAME BACK" and "Back at <store>".
   - A line "<from city> to <city> · <service>", with "leaves the country, customs papers are on the label" for a parcel abroad.
   - A route line with five stops, each with its note and time: Label made, Picked up, In transit, Out for delivery, Delivered. The marker sits at the current stop and pulses while moving; the last stop shows "about <date>" until delivered.
3. Card "Scans": "What <courier> reported, newest first." Button "Ask for new scans" ("Asking…" while it runs). One row a scan: what, where, when. A trace asked or a problem reported adds its own row on top.
4. Card "In the box": "N items, <weight> with the box." One row a line: swatch, name, variant and SKU, "× qty", each a link to #30. When part of the order is not in this box: "N lines of the order is not in this box. It ships when it is back in stock."
5. Side card "Goes to": the buyer (link to #49) with the email, then the address lines: name, street, city with region and postcode, country.
6. Side card "The label" (marked as the plugin "Parcel labels"): Courier, Service, Weight, Postage, Paid by ("The buyer, <amount>" or "The store, delivery was free"). Buttons "Copy the number", "Print it again".
7. Side card "What the buyer sees": "A page of your shop, not of the courier." The link `<store host>/track/<tracking number>`. Buttons "Email the link again", "View the page".
8. Plugin point `commerce:shipment:side`: a card of its own, such as proof of delivery with a photo.
9. Side card "Something went wrong": "Lost, late or broken. The order keeps a note of what you did." Buttons "Report a problem to <courier>" (or "A problem is reported") and "Send the items again".

## Tabs and filters
None. The page shows one parcel.

## Forms
No form of its own; the steps are confirms (see Actions). Export of this parcel: Order number, Courier, Tracking number, Service, Weight, Postage, Scans, Address, Lines.

**Report a problem** (confirm "Report a problem with this parcel?", "<courier> gets the report through Parcel labels, and the order gets a note. Money back from the courier, if any, shows in Payouts. This cannot be taken back.", with a reason; button "Report", red):

| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| What happened | text | yes | Placeholder "Such as: arrived broken, the box was open". |

Save sends the report to the courier through the label plugin and writes a note on the order. Toast "Reported to <courier>." with no Undo.

## Actions
- Main button, by state:
  - Waits for the courier: "Hand over to <courier>" follows "Email the tracking link" of the store, as Fulfilment (#44) does. With the rule on: confirm "Hand <no> to <courier>?", "It is marked as shipped and the buyer gets the tracking link by email. This cannot be taken back." Button "Hand over". Toast "<no> is on its way. The buyer got the tracking link." with no Undo. With the rule off: no confirm and no word about email; toast "<no> is on its way." with Undo.
  - Moving, out for delivery or late: "Mark as delivered": confirm "Mark <no> as delivered?", "Use it when the buyer says it arrived but <courier> sent no last scan. The order is closed and the note says it was done by hand." Toast "<no> is delivered." with Undo.
  - Delivered: "Email the buyer": opens a draft in Emails with this parcel in it.
- Ask the courier: sends a trace request through Parcel labels; "The answer lands in the notification centre." Once only; a second press says "An answer takes up to 2 working days."
- Ask for new scans: asks the plugin now; a toast says what came, or "Nothing new from <courier> since the last scan."
- Copy the number: copies the tracking number.
- Print it again: opens the same label; "No new postage is bought." Not after delivery: "A label cannot be printed again."
- Email the link again: sends the tracking link to the buyer.
- View the page: opens the tracking page of the shop in a new tab; it is a CMS page edited in the page builder.
- Report a problem: the form above. Once reported, the button only repeats what was reported.
- Send the items again: confirm "Send the items again?", "A new order is made for <buyer> with the same N lines at no charge, linked to <no>. It waits in Fulfilment like any paid order." Button "Make the order". Toast with a link "Open Fulfilment" and Undo.
- Plugin point `commerce:shipment:actions`: a button of its own in the action bar.
- Permissions: all under `...:delivery`; "Send the items again" also creates an order (`...:order`).

## States
- Loading: skeleton band and cards.
- Not found, three texts: a pickup order ("No parcel for <no>": the buyer picks it up at the shop, no label, no courier); an order not packed yet ("No parcel yet for <no>": it gets a parcel when the label is bought); else "This parcel is not here: it belongs to a store you are not looking at, or the order is gone." Link "Back to Fulfilment". With no parcel at all: "No parcel on these boards. A parcel shows up here once an order is packed."
- Pills: Waits for the courier (amber), On its way (blue), Out for delivery (blue), No scan for a while (red), Delivered (green), Came back (grey). The same words as #44.

## Live
- `commerce:<store>:orders`: a scan, a hand-over or a delivery moves the route marker, adds a scan row and changes the pill and the main button.

## Rules
1. One packed order with a label is one parcel; a partly shipped order has its first parcel on the road and the rest waits for stock.
2. An order picked up at the shop never has a parcel.
3. A parcel is "late" when the courier sent no scan for a while; only then the banner and "Ask the courier" show.
4. A trace and a problem report go once; the courier answers through the plugin.
5. Printing again buys no postage; nothing is printed after delivery.
6. "Mark as delivered" by hand closes the order and notes that no last scan came.
7. A replacement is a new free order linked to the first one, in Fulfilment like any paid order.
8. Money back from a courier for a lost or broken parcel shows in Payouts (#53), not here.
9. The buyer's tracking page is a page of the shop in the buyer's language, not the courier's page.
10. An action that sends money, an email or buys a label has one confirm and no Undo. Report a problem and a hand over with the tracking email on have no Undo; a hand over with the rule off and "Mark as delivered" keep it.

## Data
- Reads: `Shipment` (courier, service, tracking number, weight, postage, state, scans), `ShipmentLine`, `Order` and `OrderLine`, `Customer`, `Address`, `Variant`.
- Writes: `Shipment` update (state, trace asked, problem), `OrderEvent` (hand-over, delivered by hand, problem, trace), `Order` create for a replacement.
- Aggregates: none; the page shows one record.

## How to build it
- Shape: custom detail template with the tracking steps; the confirms are the shared confirm of #3. A read mode of a form (#19) can draw "The label" and "Goes to".
- One read loads the shipment with its lines, order, buyer and address.
- Scans come from the label plugin by `commerce:shipment:moved` and are stored with the shipment, so the page never calls the courier on load. "Ask for new scans" and "Ask the courier" are Oban jobs; their answers come back by the notification centre.
- Installer events: `commerce:shipment:actions` and `commerce:shipment:side` (a plugin gets the shipment and the actor, returns a button or a card), `commerce:shipment:before_label` (a reprint asks the plugin for the stored label), `commerce:shipment:moved` (notice on each scan; also an Automation trigger).
- The replacement uses the New order action of #26 with a zero total and a link to the first order.
- Tests: each pill from each state; banner only when late; trace once; reprint refused after delivery; mark delivered writes the note; hand over with the rule on (confirm, no Undo) and off (no confirm, Undo); replacement order is free, linked and lands in #44; pickup and unpacked orders show their not-found text; live scan.

## Depends on
- #10; #9 for orders.
- Pages: #44, #27, #30, #49, #53, #54.
- A label plugin (Parcel labels) through `commerce:fulfilment:carriers`.

## Decisions taken in the design
- The tracking page belongs to the shop, not to the courier.
- Commerce stores the scans the plugin sends and does not ask the courier on each page load.
- "Send the items again" makes a free linked order, not a refund.
- A courier claim goes through the label plugin; any money back lands in Payouts.
- Delivery can be marked by hand when the last scan never comes.
- A hand-over with the tracking email on and a problem report are confirms, not forms. Open: decide if a hand-over needs a form (for example a pickup time or a parcel count).
- Open: how long without a scan makes a parcel "late"; the page does not say.
- Open: scans as their own resource (`TrackingEvent` in #10) or a list kept on `Shipment`.

## Done when
- [ ] The route band, the pill and the main button follow the parcel state.
- [ ] Scans list newest first and a new scan appears without a reload.
- [ ] The late banner shows only for a quiet parcel, and the trace goes once.
- [ ] "Print it again" buys nothing and is refused after delivery.
- [ ] "Mark as delivered" closes the order with a note.
- [ ] "Send the items again" makes a free order linked to the first, waiting in Fulfilment.
- [ ] A pickup order and an unpacked order show their own not-found text.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
