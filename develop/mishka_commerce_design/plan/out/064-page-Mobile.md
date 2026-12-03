Page: On a phone: the day: overview, what needs a look, orders, packing, products, customers
---
Part of #17, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The same Commerce admin on a phone, for the day of a store: the owner looks at the sales of today and answers what needs a look; a packer reads the pick list at the shelf, ticks or scans each line and marks the parcel packed. It is not another app: every screen is a page of the big admin at a narrow width, with the same data, permissions and rules. The rules and the data of each screen are those of its big page; this issue says only how the page becomes narrow.

## Where it sits
- Menu: the phone shape of the whole menu. A bottom bar with five tabs (Overview, Orders, Products, Customers, More); the Orders tab carries the count of orders to ship (the same count as the menu, #3). "More" is a sheet with the rest of the menu, two levels: Discounts; Shipping; Payments (Tax, Payouts); Storefront (Languages, Emails); Extend (Order flow, Rules, Custom fields, Developers); Settings (Stores, master only; Plan). Its head shows where the store runs ("On your own server", "<plan> plan, Mishka Cloud" or "On Mishka Cloud").
- Route: no route of its own. Each screen is the route of its big page under `/admin/dashboard/commerce/`, below 980 px wide.
- Header of every screen: a back button or the store tile, the store name (or "All stores, seen as master") over the screen title, and the bell with the count of "Needs a look"; the bell opens the notification centre of the CMS as a full sheet.
- Screens of this page and the big page each stands for: Overview (#23), Needs a look (#23), Orders (#26), One order (#27), Packing (#44), Products (#29), Customers (#48), More (the menu).
- Opens from it: a return in "Needs a look" goes on with the return screen of #65; left carts with the carts screen of #65; a plugin update with Extend on #69; a product with One product on #66; a customer with One customer on #67; Fulfilment, Returns and Carts chips under Orders with #65; Collections and Stock under Products with #66; Segments under Customers with #67; every "More" entry with the phone page that holds its screen (#65 to #69).
- Permission: each screen has the permission of its big page.

## What it holds
1. Overview (#23). A dark card "Sales today" with a "counting" mark, the amount, "N orders today, <30 days> in 30 days", seven bars for the last seven days (today highlighted, a tooltip with the day and the amount). Three tiles of orders that wait: with the warehouse plugin "To pick", "To pack", "Packed"; without it "To pack", "Packed", "On its way"; a tile with work is amber and opens Packing or Orders. "Needs a look" with its count ("N things" or "all clear"), the first three rows and "See all N" when there are more; "Nothing waits for you" when empty.
2. Needs a look (#23). "N things, the same list as the Overview", every row, in the order of the Overview: disputes, late orders (on hold or partly shipped), returns asked for, plugin updates (master only), sold out variants, orders that wait for the payment, carts that were left. A row has a tone tile, a title and a note. An order opens One order; sold out opens Products; waiting payment opens Orders on "Unpaid"; a return, the carts and a plugin go on with their phone page.
3. Orders (#26). Chips "All", "To ship N" (oldest first), "Unpaid N"; then the chips under the tab (Fulfilment, Returns, Carts). The first five cards: order number, age, total; buyer name with the name in their own script; the first item and "and N more"; the payment pill and the shipping pill; in All stores the store name. Empty: "Nothing to ship", "Every paid order is packed. New ones land here by themselves."
4. One order (#27). A step bar of the store's order flow (#28) with done, current and coming steps; "Now: <step>", "Next: <step> · <who>", "placed <age>"; the total; payment pill, shipping pill and method. A buyer card (avatar, name, place, email) that opens One customer (#49). Up to three lines (photo tile, name, variant, shelf, total, quantity times price) and "N items, <weight> · <shipping>" with "N more lines". One wide button at the thumb, by where the order stands:
   - to pick or to pack: "Pack it" (opens Packing), with the label cost;
   - packed: "Hand to the courier";
   - a pickup order: "Ready for pickup" (to pick or to pack) and "Handed over" (ready), the same confirm and Undo as #27; its pill, "Now" and "Next" read To get ready, Ready for pickup, Handed over, and its line says "Pickup at the shop". It is not in the packing queue;
   - on its way: "Follow the parcel" (a toast with the tracking number and a link to One shipment #45);
   - delivered: "Send the invoice again";
   - on hold: "See what is missing";
   - waiting for the payment: "Remind the buyer to pay";
   - closed: "Open it on the big screen" (#27).
5. Packing (#44). The parcel card: order number, "Parcel N of M", buyer and place, carrier, shipping, weight (and the store in All stores), a progress bar "N of M". The pick list sorted by shelf: a large tick box, the line name, its SKU, the shelf and the quantity; a ticked line is struck through. "Next parcels": up to four, oldest first, an age over two days in red; a press picks that parcel. At the thumb two buttons: "Scan" and "Mark the parcel packed". Empty: "Every parcel is packed" and how many wait for the courier.
6. Products (#29). Chips Collections and Stock; six cards: photo tile, name, price, stock note in its tone, the store in All stores.
7. Customers (#48). Chip Segments; six buyers by last order: avatar, name, "N orders · <spent>", the store in All stores, the age of the last order.
8. More. The menu sheet described above, a "Reviews" entry only while the Product reviews plugin is on, and the plugin point `commerce:mobile:tabs`.

## Tabs and filters
- Bottom bar: the first level of the menu; the tab of the screen is lit.
- Orders: chips All, To ship, Unpaid. The choice is kept per phone screen.
- Every other filter of a big page shows as chips or in a sheet, as gervaz does it on a narrow screen.

## Forms
- No form on this page. A form of a big page opens as a full sheet, one group at a time, Save at the thumb (#66 to #69 show them).
- Export (#3), export only: "the orders on the phone", columns Order, Buyer, Items, Total, Payment, Shipping.

## Actions
- Pack it: opens Packing for this order.
- Tick a line: marks it in the box, or takes the tick away.
- Scan: the camera reads the code on the shelf or the product and ticks the next open line. Toast "Scanned <SKU>: <line>, shelf <shelf>." When all are ticked it says to mark the parcel packed.
- Mark the parcel packed: only when every line is ticked (else "Tick N more lines first, or scan them."). Asks "Buy the label for <cost>?", "Parcel labels buys <carrier> postage for <No>. The order moves to Packed. This cannot be taken back." (button "Buy and pack"), then buys the label, prints it with the slip, moves the order to Packed. Toast "<No> is packed, with its label for <cost>." with no Undo.
- Hand to the courier: moves the order to On its way. With the tracking email rule on it asks first: "Hand <No> to <carrier>?", "It is marked as shipped and the buyer gets the tracking link by email. This cannot be taken back.", and the toast "... The buyer got the tracking link." has no Undo. With the rule off: no confirm, toast "<No> is handed to <carrier>." with Undo, and the timeline line says nothing of a link.
- Send the invoice again, Remind the buyer to pay: one email each through the CMS mailer, with a toast.
- Every change is the same change as on Fulfilment (#44) and One order (#27), with the same confirm and the same Undo or none, so the big screen and the phone agree.
- Stores in More is locked for a store admin: "Only the owner of this install, a master user of the CMS, opens Stores. Ask them if it is needed."

## States
- Loading: card skeletons inside the screen.
- Empty: "Nothing to ship", "Every parcel is packed", "Nothing waits for you".
- Pills: the payment and shipping pills of #26 (Paid, Awaiting payment, Pay on delivery, Payment failed, Refunded, Partly refunded, Disputed, Canceled; To ship, On hold, Packed, Partly shipped, On its way, Delivered, Returned, Nothing to ship; a pickup order reads To get ready, Ready for pickup, Handed over).
- All stores: every card names its store; money of each order in its own currency.
- Store admin: the plugin update row is not in "Needs a look"; Stores is locked.

## Live
- `commerce:<store>:orders`: sales today, the bars, the wait tiles, the Orders tab count, the cards and the queue of Packing.
- `commerce:<store>:stock`: the sold out row and the stock notes of Products.
- `commerce:<store>:returns`, `commerce:<store>:carts`: their rows of "Needs a look" and the bell.
- `commerce:<store>:plugins`: the plugin update row, the Reviews entry, the wait tiles with or without the warehouse plugin.

## Rules
1. A phone screen shows the same records and counts as its big page: the bell, "Needs a look" and the Overview share one list.
2. The oldest paid order is packed first.
3. A parcel is marked packed only when every line is ticked or scanned.
4. A change made on the phone is the change of the big page and fires the same events.
5. A plugin part shows on the phone only when the plugin is on in that store.
6. No screen scrolls sideways; every control is at least 44 px.
7. A plugin column of a big table becomes one more line of the card; a plugin card or step shows in the same place.
8. A tablet gets the big screen with the menu folded, not the phone frame.
9. An action that sends money, an email or buys a label has one confirm and no Undo.

## Data
- Reads, writes and aggregates: the same as #23, #26, #27, #44, #29 and #48; nothing is read only for the phone.
- "Needs a look": one read shared with the Overview and the bell (`topbar:needs`).
- The wait tiles: the lane aggregate of Fulfilment (#44).
- The Orders tab count: the "orders to ship" count of the menu (#3).
- Sales today and the seven bars: the grouped aggregate of the Overview (#23).

## How to build it
- Every list is the gervaz table of its big page in its card shape (#3); the chips are its tabs and filters; "load more" at the foot.
- The bottom bar and the "More" sheet are one Commerce layout part, built from the same `sidebar:menus` entries; no second menu is written.
- One order and Packing are the custom templates of #27 and #44 at a narrow width: the step bar, the pick list with tick boxes, and one wide action at the thumb.
- Scan uses the camera through `Phoenix.LiveView.JS` where it can; a small hook only for the camera.
- Tick state of a pick list: Open (below).
- Installer event: `commerce:mobile:tabs` (a plugin gets the store and the reader, returns an entry for "More": label, icon, route).
- Tests at 390 px wide, acting like a person: the five tabs, More two levels, the needs rows and where each leads, the Orders chips, pack a parcel by ticks and by scan, hand to the courier with and without the email rule (confirm and no Undo with it on, Undo with it off), no Undo after a label, All stores names the store, store admin sees Stores locked, nothing scrolls sideways.

## Depends on
- #17; the stages of the pages it shows: #13, #9, #10, #5, #12.
- Pages: #23, #26, #27, #28, #44, #45, #29, #48, #49, #65, #66, #67, #68, #69.
- Needs: #19 (cards and chips of a narrow table), #20 (core).

## Decisions taken in the design
- Five tabs in the bottom bar; the rest under "More" with the second level shown under each entry.
- The Overview on a phone is sales today, the waiting work and "Needs a look", nothing more.
- One order ends in one wide button chosen by the step the order is at.
- Packing is a pick list by shelf with large ticks, a Scan button and "Mark the parcel packed".
- Lists show five or six cards and a link to the rest.
- A screen shows its first five or six cards with a fade at the foot; the rest is one press away.
- "Start again" exists only in the drawing; it is not built.
- Open: whether a tick on a pick list is saved (so two packers share it) or kept only on the phone until "packed".
- Open: no "Ask Automation" button is drawn on the phone screens.

## Done when
- [ ] Each screen is reached and used at 390 px wide.
- [ ] The bottom bar and More open every page of the menu, two presses at most.
- [ ] "Needs a look" equals the Overview list and the bell count.
- [ ] A packer ticks or scans every line and marks the parcel packed; the big Fulfilment page shows it.
- [ ] Hand to the courier and Undo match the big pages.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo.
- [ ] No screen scrolls sideways and every control is at least 44 px.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
