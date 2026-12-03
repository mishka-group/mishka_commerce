Page: Fulfilment: orders as lanes: to pick, to pack, to hand over
---
Part of #10, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The packing team sees every paid order on its way out, as lanes that follow the store's order flow: pick, pack, wait for the courier, on its way, delivered, on hold. They pack many orders with one press (labels bought, slips printed), hand parcels to the courier, mark pickup orders ready, and work from a pick list sorted by shelf. It takes the place of the "unfulfilled orders" view and the shipping apps of other shop platforms.

## Where it sits
- Menu: "Fulfilment" under "Orders". The menu count of "Orders" is the number of orders to send, the same as this page.
- Route: `/admin/dashboard/commerce/fulfilment`. The chosen lane and view are in the URL.
- Breadcrumb: "Commerce" (#23), "Orders" (#26), "Fulfilment".
- Opens it: a box of the map on Live view (#24), the pipeline of the Overview (#23), Orders (#26), Order flow (#28), Shipping (#42), Extend and One plugin (#58, #59), "On a phone: the day" (#64) and "On a phone: selling" (#65).
- Opens from it: a parcel (packed, on its way, delivered) opens One shipment (#45); any other row opens One order (#27); a held order's notice opens #27; "Change the steps" and an own step open Order flow (#28); "Rates and zones" in a courier drawer opens Shipping (#42).
- Permission: `admin:dashboard:commerce:delivery`.

## What it holds
1. Header line: "All 3 stores." in All stores, then "N paid orders to send, N parcels packed and N parcels on the road. N orders on hold. N orders wait at the shop for the buyer." (the last two only when not zero).
2. The lanes strip, one card a lane, in the order of the store's flow:
   - "To pick" (only where the Warehouse plugin is on; a puzzle mark says a plugin added it), "To pack", "Waits for the courier", "On its way", "Delivered" (or the name the store gave its last step on #28), "On hold".
   - Each card: name, count, a note ("next: <next step>", "N older than 2 days", "the last step", "something is missing"), and a small bolt with the number of Automation workflows that start at the next step (one store, Automation on).
   - "On hold" turns red when it holds an order.
   - A step the store added on Order flow shows as a dashed card after the lane it follows, with "N orders at it"; pressing it says the step is marked done on its own page, with a link to #28.
   - Plugin point `commerce:order:steps` (a step of its own, such as a quality check) and a button "Change the steps" that points to #28.
3. A courier band, shown while something is packed or packable: "<courier> comes today at 16:00", "N parcels packed and waiting, N more can still make it.", a bar of the day with "1 h 40 min left", button "Hand over N parcels".
4. The list card for the chosen lane: its title and one line ("Paid and ready. "Pack" buys the label and prints it with the slip."), a switch "By order" / "Pick list" on "To pick" and "To pack".
   - By order, columns: Order (number, a shield mark for a payment risk, a shop mark for pickup, "paid <ago>" in red past 2 days), Items (up to three swatches, first item, "N items · N lines · gift note", or the hold reason on "On hold"), Buyer (name, place), Store (All stores), Delivery (the rate name, or the courier once packed, or "Pickup at the shop"; under it the weight with "· abroad", the tracking number, "no label" or "waits for the buyer"), then a state pill or the lane's button.
   - Pick list, columns: a tick, Take from the shelf (swatch, product and variant, SKU), Shelf, Pieces, For ("N orders"). One line a variant summed over "To pick" and "To pack", sorted by shelf. A tick strikes the line through.
   - At most 9 rows; the footer says how many more wait ("They move up as the ones above go on.") or "Oldest first, so nothing waits behind a newer order."; on Delivered "The newest first. Older ones are in Orders."
5. Side card "Couriers" (marked as the plugin "Parcel labels"): "Labels and tracking come from a plugin. Commerce only asks for them." One row a courier of the stores in view plus the one for parcels abroad: name, "<store> · N on the road", percent on time (amber under 94%). Plugin point `commerce:fulfilment:carriers`: a courier or a warehouse of its own.
6. Side card "How fast it goes out" (30 days): From paid to shipped (days), Arrive on time (%), Come back (% of orders), Postage of a usual parcel. Tip: the first held order and its reason, or "Nothing is on hold. Orders paid before 14:00 leave the same day."
7. Side card "When a parcel is handed over", three switches:
   - "Email the tracking link": the buyer follows the parcel on a page of the shop, in their language; the same switch is the workflow of the shipping step on #28 and a rule on Rules (#57).
   - "Print the packing slip with the label": one PDF, slip first.
   - "Ask for a signature above <amount>": an amount per store currency; costs more postage.

## Tabs and filters
- The lanes are the tabs; each shows its count. Opening the page picks the first busy lane among pick, pack, waits and on its way.
- "By order" / "Pick list" on "To pick" and "To pack" only.
- Sort: oldest paid first; "Delivered" newest first.
- No search on this page; Orders (#26) is the place to find an order.

## Forms
No form of its own. Export takes out the pick list (export only): Shelf, SKU, Product, Variant, Pieces, Orders.

## Actions
- "Buy labels and pack N" (top bar): confirm "Pack N orders?", "Parcel labels buys the postage for <sum> and opens one PDF with every label and slip. Orders on hold are left out. So are N orders that the buyer picks up at the shop or that a risk check holds. This cannot be taken back." Button "Buy and pack". Toast "N orders packed, with their labels for <sum>." with no Undo. Nothing packable: "Pick the items first." or "Every paid order is packed."
- "Print the pick list": opens the list to print, "N lines, sorted by shelf", or "Nothing to pick right now."
- Row "Picked": moves the order to "To pack". Toast "1 order picked. Next: pack." with Undo.
- Row "Pack": confirm "Buy the label for <cost>?", "Parcel labels buys <carrier> postage for <number>. The order moves to Packed. This cannot be taken back." Button "Buy and pack". No Undo.
- Band "Hand over N parcels": with "Email the tracking link" on, confirm "Hand over N parcels?", "They are marked as shipped and each buyer gets the tracking link by email. This cannot be taken back." ("What waits at the shop for its buyer stays." when a pickup order waits). Toast "N parcels handed over. Each buyer got the tracking link." with no Undo. With the rule off: no confirm and no word about email; toast "N parcels handed over." with Undo.
- Row "Hand over": with "Email the tracking link" on, confirm "Hand <number> to <carrier>?", "It is marked as shipped and the buyer gets the tracking link by email. This cannot be taken back.", no Undo; with the rule off, no confirm and the toast has Undo.
- Pickup order: "Ready for pickup" (To pack) asks "Tell <name> that <number> is ready?", "<name> gets an email by the CMS mailer with the place and the opening hours of the shop. This cannot be taken back.", then moves it on, with no Undo; "Handed over" (Waits) closes it, with Undo.
- Held order: "Risk hold" opens a notice "<no> is held: the payment has a high risk. Open the order and answer it: it is fine, or cancel and refund." with a link to #27.
- A courier row: opens a drawer: chips (on time, parcels), "In the last 30 days" (Parcels sent, Arrived on time, Days on the road usual, Lost or damaged), "On the road now" (up to 5 parcels), "Open to plugins", button "Rates and zones" to #42.
- A switch: toast ""Email the tracking link" is on now, in this store." with Undo. In All stores the switches are locked: "Each store has its own. Open one store to change it."

## States
- Loading: skeleton lanes and rows.
- Empty lane: "Nothing here right now" and "New paid orders land in the first step by themselves."; on To pack while orders wait to be picked: "Orders show up here once they are picked."; "Nothing is on hold" on "On hold".
- Parcel pills: Waits for the courier (amber), On its way (blue), Out for delivery (blue), No scan for a while (red), Delivered (green), Came back (grey); "Handed over" (green) for a pickup order.
- All stores: a Store column, sums in USD, lanes of every store together; own steps name their store.

## Live
- `commerce:<store>:orders`: a paid order lands in the first lane; a step, a label, a hand-over or a delivery moves the row and every lane count, the header line, the band and the menu count.
- `commerce:<store>:plugins`: the Warehouse or Parcel labels plugin switched on or off adds or removes "To pick" and the label steps.

## Rules
1. An order is in the lanes when it is paid, cash on delivery or partly paid. Pick and pack hold orders not yet sent; Waits holds packed orders; On its way holds shipped and partly shipped; Delivered and On hold as named.
2. "To pick" exists only in a store with the Warehouse plugin on; elsewhere a paid order starts in "To pack".
3. A label is bought only for an order that can be packed: never for a held order or a pickup order.
4. A pickup order has no label and no courier: ready for pickup, then handed over.
5. Bulk pack leaves out held and pickup orders and says how many.
6. Hand over sends the tracking link only when "Email the tracking link" is on.
7. A row past 2 days in a lane before shipping is marked late.
8. The three switches belong to one store; its admin changes them, and All stores only shows them.
9. Lane counts are the same numbers as the Overview pipeline and the menu count.
10. An action that sends money, an email or buys a label has one confirm and no Undo. Picking, and a hand over with the tracking email off, keep their Undo.

## Data
- Reads: `Order` (pay state, fulfilment state, hold reason, gift, risk, pickup), `OrderLine` with `Variant`, `FlowStep` (the store's steps and their names), `Shipment` and `ShipmentLine` (courier, tracking, state), `Customer`, `Location` (shelf), `ShippingRate` (name), the label plugin's costs.
- Writes: `Order` fulfilment state and `OrderEvent` for every move, `Shipment` create on pack, settings of the switches through `Settings.define/3`.
- Aggregates: one grouped count of orders by lane (shared numbers `lanePick`, `lanePack`, `lanePacked`, `laneWay`, `laneHold`); the speed card from one 30-day aggregate.

## How to build it
- Shape: custom lanes template over the same live rows as the Orders table; the list view is the gervaz table. A lanes template for gervaz is asked in #19.
- One async read per lane (stream, page of 9 with "more"), one grouped count for the strip.
- Pack many is an Oban job: it asks the label plugin for each label, writes the `Shipment`, then makes one PDF; the toast says it runs and the notification centre tells when the PDF is ready.
- Installer events: `commerce:order:steps` (a plugin adds a step to the flow), `commerce:fulfilment:carriers` (a courier or warehouse adds itself: name, rates, label), `commerce:shipment:before_label` (may refuse a label), `commerce:shipment:moved` (notice on every move).
- Automation: each step of #28 can start workflows; the count shows on the lane before it.
- Tests: lane membership for each pay and fulfilment state; no "To pick" without the Warehouse plugin; bulk pack skips held and pickup; no label for pickup; hand over with the rule on (confirm, no Undo) and off (no confirm, Undo); no Undo after a label; late mark; switch lock for a store admin; counts equal the Overview; live move.

## Depends on
- #10; #9 for orders and the flow.
- Pages: #26, #27, #28, #42, #45, #57.
- #19 (lanes template), #21 (cash on delivery), #22 (workflows on steps).

## Decisions taken in the design
- Lanes follow the store's own order flow, named as the store named its steps.
- Picking is a plugin step (Warehouse), not part of Commerce.
- Labels and tracking come only from a plugin (Parcel labels); Commerce asks for them.
- "Pack" buys the label and prints the slip in one press.
- The sending switches are one store's own, the same switches as on Rules.
- Open: the courier pickup time (16:00) and the same-day cut (14:00) have no setting on any page.
- Open: what packing does when no label plugin is on.
- A bought label has no Undo: a carrier may not give the postage back, so packing asks once first.

## Done when
- [ ] Every paid order is in exactly one lane, and the counts match the Overview and the menu.
- [ ] "To pick" shows only where the Warehouse plugin is on.
- [ ] Bulk pack buys labels for packable orders only and opens one PDF.
- [ ] Hand over marks shipped and emails the link only with the rule on.
- [ ] A pickup order never asks for a label.
- [ ] The pick list sums each variant over its orders, sorted by shelf.
- [ ] A store admin cannot flip a sending switch.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
