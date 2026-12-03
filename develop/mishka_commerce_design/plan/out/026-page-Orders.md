Page: Orders: every order and its state
---
Part of #9, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner, the shop manager and the packers see every order of the store with its payment state and its delivery state. They find an order by number, name, email or SKU, see what must ship, pack many orders at once, print packing slips, and enter a sale made by phone, at a market or by message. It is the order list of the shop platforms people know, with the fulfilment lanes counted in its tabs.

## Where it sits
- Menu: "Commerce", entry "Orders". The entry shows a count: the orders to ship (the same number as the "To ship" tab and the Overview).
- Route: `/admin/dashboard/commerce/orders`. Tab, product, way to pay, period, search and view are kept in the URL.
- Breadcrumb: "Commerce" (opens #23), then "Orders".
- Opens it: the dark band of #23 (with a tab chosen), the needs list of #23 ("orders wait for the payment" opens the Awaiting payment tab), One product #30 ("its orders", product chosen), One discount #52 ("the orders that used it").
- Opens from it: a row opens #27 (`/admin/dashboard/commerce/orders/:id`); "Open the order" in the gift note drawer opens #27; the toast after New order links back here.
- Under it in the menu: Fulfilment #44, Returns #46, Abandoned carts #40.
- Permission: `admin:dashboard:commerce:order` shows the page.

## What it holds
1. All stores banner, only for a master on All stores: "All 3 stores. The table has a Store column, each total is in the money of its store and the sums are in USD." (the store count is counted).
2. Five stat tiles. A number slides when it changes.
   - To ship: paid (or cash on delivery, or partly refunded) orders not packed yet, the lanes "to pick" plus "to pack" of #44. Under it: "N on hold, M packed" or "M packed and ready".
   - Awaiting payment: orders whose payment is pending. Under it: "ships once it is paid".
   - Returns to answer: returns in state requested. Under it: "a buyer waits" (red tile) or "no request is open" (green tile).
   - Orders today: orders placed today, with the sales of today under it.
   - All orders: the count since the start of the store.
3. Saved views (see Tabs and filters).
4. State tabs with counts.
5. Toolbar: search, product select, "Paid with" select, period select, the plugin point `commerce:orders:filters` ("a filter of its own"), and on the right the sum text: "N orders, $X paid." (with the product name when one is chosen, "in USD" on All stores). For test orders: "N test orders, in no sum."
6. A mark banner when a view of a mark is on (risk, pickup, test), with its sentence and "Show every order".
7. Bulk bar, when rows are ticked: "N selected", "all can be packed" or "M of them can be packed now", Mark as packed, Print packing slips, the plugin point `commerce:orders:bulk_actions` (for example "Buy labels" of the plugin Parcel labels), and a close button.
8. The table, newest first. Columns in order: tick box, Order (number as a link, marks, age), Customer (avatar, name, city and country), Items (up to three thumbnails, the first line "name, variant x qty", "N items", "+M more", the coupon code), Store (All stores only), the plugin point `commerce:orders:columns` (for example "Note" of the plugin Gift notes: a gift button that opens the note), Total (amount in the order's currency, the way it was paid under it), Payment pill, Delivery pill.
   - Marks after the number: a beaker for a test order, a shield for a payment risk (red high, amber look at it, grey when answered), a shop icon for pickup at the shop. Each has a tooltip in words.
   - The age turns red with "paid 2d ago" when an order to ship waits more than two days, and for an order on hold.
   - The total is grey for a failed or canceled order.
9. Footer: "Showing N of the M latest orders. The store has T in all." or "Showing N of the M orders that match, among the latest." and "Load older orders" (14 more each press). On the test view: "Test orders hold no stock, pay no one and are in no report."

## Tabs and filters
- Tabs: All; To ship (paid, cash on delivery or partly refunded, delivery state new); On hold; Packed; On its way (shipped or partly shipped); Delivered; Awaiting payment (payment pending); Refunded or returned (refunded, partly refunded, or delivery state returned); Failed or disputed. The lane tabs count with the same lanes as #44.
- Search: "Search a number, name, email or SKU…". It matches the order number (a leading `#` is dropped), customer name, email, city and the name and SKU of every line, case insensitive. A search belongs to its store: after a store switch it starts empty.
- Product: "Every product" or one product of the store (on All stores each name carries its store).
- Paid with: "Any way to pay", then only the ways used by the orders shown: Card, Apple Pay, Bank transfer, Cash on delivery, Konbini, PayPal, Cash, No charge.
- Period: Any time, Today, Last 7 days.
- Ready saved views: "Every order", "To ship, placed today", "On hold this week", "Cash on delivery, on its way", "Risk to look at", "Pickup at the shop", "Test orders". A ready view with no row is not shown. "Save this view" as in #3.
- Sort: newest first, fixed.
- All filters combine. A change of tab, product, way or period shows a short loading state and clears the ticks.

## Forms
**New order** (one standard form in a drawer; submit "Create the order"). Sub text: for a sale made by phone, at a market or by message; it gets the next number of the store and shows in Orders like any order.

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Store | select | yes | A master picks the store; the products below follow it. A store admin sees "You are an admin of this store only." |
| Buyer email | text, up to 80 | yes | "This does not look like an email." |
| Product and variant | select | yes | Live products of the store, only variants in stock: "name, variant · price · N in stock". Error: "Choose a variant of <store>." |
| Quantity | number 1 to 999, whole | yes | "A whole number is needed.", "Only N in stock." |
| Paid by | select | no | Cash, it is paid (default); Bank transfer, mark as paid later; Send a payment link. |
| Delivery | choice cards | no | Ship it (uses the rates of the store, default); Handed over (nothing to ship). |
| Email the receipt | toggle | no | On. "Off creates the order quietly." |

Save makes the order through the same path every admin-made order takes (New order, a replacement after a return, a cart made into an order), creates the customer when the email is new, and puts it at the top of the list. Toast: "The order for <email> is created in <store> and the receipt is sent. It is at the top of Orders." with a link "Open the orders" (without the receipt part when quiet).

## Actions
- Press an order number: opens #27 with that order.
- Tick a row, or the head box to tick every row shown.
- Mark as packed (bulk): only ticked orders that are paid, not packed and not held for risk are packed; each gets a timeline line "Marked from the list of orders". Toast "N orders marked as packed. They wait for the courier." or "... M skipped: packed already, on hold or not paid.", with Undo: no label is bought and no email goes out. When none can: a warning toast and no change. Permission `admin:dashboard:commerce:delivery`.
- Print packing slips (bulk): a PDF, one page an order, no prices on gift orders. Toast names the file.
- Buy labels (bulk, plugin Parcel labels on `commerce:orders:bulk_actions`): a confirm "Buy N labels?" with the postage total that names the skipped ones ("1 of the selected is skipped", "M of the selected are skipped") and ends with "This cannot be taken back." (button "Buy and print"); skips orders that have a label, are on hold or not paid; each order gets its tracking number and moves to Packed. Toast "N labels bought for <total>. The PDF is ready to print." with no Undo.
- Gift note button (plugin Gift notes): opens a drawer with the note and what the plugin does.
- New order: opens the form. Permission `admin:dashboard:commerce:order`.
- Import / Export (#3): columns Order number, Placed, Customer, Email, Lines, Total, Payment, Fulfilment, Tracking, Tags, Delivery way, Risk level, Invoice number, Credit notes; an import matches on Order number or Id. Export covers the rows of the view, not only the loaded ones.
- Load older orders: adds 14.
- Clear the selection: the close button of the bulk bar.

## States
- Loading: placeholder rows while the tab, product, way or period changes.
- Nothing found: "No order matches". With a search: "Nothing fits "text". Try an order number like KC-10482, part of an email or a SKU." Without: "No order is in this state for this product, way to pay and time." Button "Show every order" clears search, tab, product, way, period and mark.
- Empty store: the empty state of #3 with New order.
- Payment pills: Paid (green), Awaiting payment (amber), Pay on delivery (blue), Payment failed (red), Refunded (grey), Partly refunded (blue), Disputed (red), Canceled (grey).
- Delivery pills: To ship (amber), On hold (red), Packed (blue), Partly shipped (blue), On its way (blue), Delivered (green), Returned (grey), Nothing to ship (grey). A pickup order reads To get ready, Ready for pickup, Handed over.
- Store admin: one store, no Store column, no store choice in the form.
- All stores: Store column, money of each row in its own currency, sums in USD, product names carry their store. Bulk actions still act on each order in its own store.

## Live
- `commerce:<store>:orders`: a new order slides in at the top with a short highlight; a change of payment or delivery state moves the row, the tab counts, the tiles and the menu count.
- `commerce:<store>:returns`: the "Returns to answer" tile.
- `commerce:<store>:stock`: the variants offered in New order.
- `commerce:<store>:plugins`: a plugin column, filter or bulk action appears or leaves.
- The Live / Paused switch of #3 holds the list still.

## Rules
1. "To ship" counts orders that are paid, cash on delivery or partly refunded and whose delivery state is new. It is the same number as the menu, #23 and the lanes "to pick" plus "to pack" of #44.
2. The sum counts paid money only: failed, pending and canceled orders add nothing. On All stores each order is changed to USD at today's rate.
3. Test orders (paid in the test mode of the provider) are in no tab, no sum, no tile and no report; only the "Test orders" view shows them.
4. Mark as packed skips an order that is not paid, already packed, on hold, or held for a high payment risk while the store's risk hold is on.
5. Buy labels skips pickup orders, test orders, held orders and orders that have a label.
6. New order only offers variants in stock and refuses a quantity above the stock left.
7. A store admin sees and changes only the orders of the store. A master on All stores sees every store and acts per order in its store.
8. An order of another store never opens inside one store.
9. An action that sends money, an email or buys a label has one confirm and no Undo.

## Data
- Reads: `Order` (number, state of payment and delivery, total, currency, method, coupon, test flag, pickup, inserted_at, site_id), `OrderLine` (name, variant, SKU, quantity), `Customer` (name, email, city), `Return` (state), `StockLevel` (for the form), `SavedView`; the risk level of a payment from `mishka_pay`.
- Writes: `Order` and `OrderLine` (New order), `Customer` when new, `OrderEvent` (packed from the list, label bought), `SavedView`.
- Aggregates: the tab counts and the tiles in one grouped aggregate over `Order` by payment and delivery state; the sum of the view in one aggregate; "Returns to answer" is a count on `Return`.

## How to build it
- gervaz table on `Order` with tabs and counts, filters as read arguments, row ticks and bulk actions, `realtime` on the orders topic, `pagination` `:load_more` of 14, `url_sync` bidirectional. Rows by stream, read async. One read `:list_for_admin` loads customer and first line in one query; the head cards and tab counts in a second async grouped read (head cards wait for #19).
- New order: gervaz form in `:standard` mode in a drawer, actions `:create_by_admin` on `Order`; the same action serves replacements and carts made into orders.
- Saved views and export wait for #19; export runs as an Oban job and tells the admin by `MishkaCmsCore.Notify.deliver/2`.
- Installer events: `commerce:orders:filters` (a plugin gets the current filter values and returns extra filter definitions), `commerce:orders:columns` (gets the row and returns a cell), `commerce:orders:bulk_actions` (gets the ticked orders and returns buttons with their action). New order fires `commerce:order:before_place` and `commerce:order:placed`.
- Automation trigger events: `commerce:order:placed`, `commerce:order:paid`.
- Tests: each tab count against known orders; To ship equals the lanes of #44; filters combined; search by number, email and SKU; test orders out of every count; bulk pack skips the right orders; New order validation (email, stock, whole number) and the receipt toggle; live insert; All stores column and USD sum for a master only; tenant isolation; permission denied.

## Depends on
- #9; #8 for checkout and orders; #10 for the lanes and labels; #11 for returns.
- Pages: #23, #27, #30, #44, #46, #52.
- #19 (saved views, export, head cards), #21 (cash and bank transfer as ways to pay).

## Decisions taken in the design
- The tabs follow the fulfilment lanes, so one list answers "what must ship".
- Refunded, partly refunded and returned share one tab; failed and disputed share one tab.
- Risk, pickup and test are marks shown as views, not tabs.
- Paging adds 14 rows per press, not infinite scroll.
- New order has three ways to pay: cash paid, bank transfer paid later, a payment link.
- New order is one form of seven fields, not a wizard: a sale by phone is typed in one go.
- Open: the permission of the bulk delivery actions (`delivery` is assumed).

## Done when
- [ ] The five tiles and the tab counts are right and match #23 and #44.
- [ ] Tabs, search, product, way to pay and period combine and stay in the URL.
- [ ] A new order slides in without a reload and moves the counts.
- [ ] Mark as packed packs only the orders that can be packed and says how many were skipped.
- [ ] New order checks email, stock and quantity, makes the order and sends the receipt when asked.
- [ ] Test orders show only in their view and change no number.
- [ ] A master on All stores sees the Store column and the USD sum.
- [ ] A plugin adds a column, a filter and a bulk action; switched off, none of them shows.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
