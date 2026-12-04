Page: Stock: what is on the shelf, what is held, what is on its way
---
Part of #5, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner and whoever keeps the shelf see every variant of the store with what can be sold now, what open orders hold, what is on the shelf and what is on its way. They change a number by hand, count the whole shelf in one go, expect and receive a batch, move units between the places of the store and see every change in a log. Buyers who wait for a sold out variant are told by email when its batch arrives. It replaces the inventory page of the shop platforms people know, without the bins and pick walks of a warehouse system, which stay a plugin.

## Where it sits
- Menu: "Commerce", entry "Products", under it "Stock".
- Route: `/admin/dashboard/commerce/stock`. Tab, sort, search and view are kept in the URL.
- Breadcrumb: "Commerce" (#23), "Products" (#29), then "Stock".
- Opens it: the menu; a line of the stock watch of #23; the phone page #66.
- Opens from it: a variant opens its drawer, and "Open the product" in it opens #30; an order chip of the log opens #27.
- Permission: `admin:dashboard:commerce:stock` shows the page and allows every change on it.

## What it holds
1. All stores banner, only for a master on All stores: "All 3 stores. Each store keeps its own stock; the value at cost is summed in USD."
2. Five stat tiles (numbers slide):
   - Units to sell: sum of "to sell", sets left out. Under it "in N variants".
   - Held by open orders: "paid or awaited, not shipped yet".
   - Sold out: sold out variants of live products. Under it "N more variants low" or "nothing else is low".
   - On its way: units in batches not received. Under it "N batches, the next in N days" or "no batch is expected".
   - Stock at cost: on the shelf times the cost of one, "what the shelf holds" ("in USD" on All stores).
3. Card "On its way" (on All stores only when a batch exists): "Press Receive when it is on the shelf and every variant in it goes up." Button "Expect a batch". One card per batch, soonest first: name, where it comes from, a pill with the day ("today" or "Dec 4, in 2 days", green within 2 days), its lines (colour, product and variant, "+units"), a sum ("N units, brings back N sold out variants, N buyers wait") and "Receive".
4. Saved views, tabs, toolbar: search, sort, the plugin point `commerce:stock:filters` (a filter of its own, such as a supplier) and "N variants, M to sell.".
5. A mark banner when a view of a mark is on, with "Show every variant" (texts in Tabs and filters).
6. The count bar in count mode: "Counting the shelf", "N variants changed" (and how many are wrong), Cancel, "Save the count".
7. The table, columns in order: Variant (colour tile, product name as a button, variant label, SKU, marks "draft", "off the site: sold out", "a set" with its parts as a tooltip, "N buyers wait"), Store (All stores only), To sell (number and pill; an input in count mode), Held by orders, On the shelf ("its parts" for a set), On its way ("+N"), Low from (a button with the number), Lasts about, a button "Change the stock". 12 rows, "Show more variants" adds 12. Footer: "Showing N of M variants. To sell is what a buyer can order now; on the shelf is that plus what open orders hold." and, with sets, "A set counts through its parts, so it adds no units of its own."
   - Lasts about: sold out reads "back soon" (green, a batch is coming) or "nothing coming" (red); else "no sales yet", "over 4 months" or "N days" (amber under 14).
8. Card "What moved": "Every change of stock, newest first. An order writes its own line as it comes in." A switch All, By hand, Orders. A line: the change (+ green, minus red, 0 grey for a move between places), product and variant, a note ("Sold through the checkout", "Sold by hand, in the admin", or the note and who), the order number as a link or the reason pill, the age. 8 lines, "Show more" adds 8. A new line is highlighted.
9. Card "Rules of the stock": two switches (see Actions) and three fixed lines: "When a variant is sold out: As its product says: stop, pre-order or email"; "An order holds its units: From the checkout until it ships"; "An unpaid order: Holds them for 3 days".
10. Card "Where the stock is": per store its city ("The address parcels leave from") and units on the shelf, then its places, each with "N units" and "in N variants". Buttons "Move stock" and "Add a place", the plugin point `commerce:stock:locations` (a place of another kind, such as a warehouse with bins or a market stall), and a note that names the real places of the store ("The shop is the one place of this store" or "The places of this store are Shop and Storeroom"), says every place counts as stock to sell, and ends "A warehouse system with bins, scanners and pick walks stays a plugin."

## Tabs and filters
- Tabs: All; Sold out (state out, live products); Low (state low, live products); Held by orders (held above 0); On its way (a batch brings it). A tab change shows a short skeleton.
- Search: "Search a product, option or SKU…": product name, second-language name, variant label, SKU. A search belongs to its store.
- Sort: What needs you first (default: sold out, low, in stock, then fewest to sell), Product A to Z, Most to sell first, Runs out soonest (no sales last).
- Ready views: "Every variant"; "Low or sold out, nothing on its way" (mark: live, not a set, not in stock, nothing coming; sort Runs out soonest), banner "Only variants of live products that are low or sold out with no batch on its way. Expect a batch for them, or let them run out."; "Buyers wait for it" (mark: buyers wait), banner "Only sold out variants that buyers left their email for. Receiving a batch sends them "It is back" by the CMS mailer."; "Held by orders, runs out soonest". A ready view with no row is not shown. "Save this view" as in #3.

## Forms
**Change the stock** (drawer; submit "Save the stock"). Sub: "<product>, <variant> · <SKU> · N to sell now, M more held by open orders".

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| What happened | choice cards | yes | Add ("Units came in", default), Take away ("Units are gone"), Set to ("You counted the shelf"). |
| Units (Set to: "Units on the shelf to sell") | number | yes | Whole; Add and Take away at least 1; Set to 0 or more and not the number it has; at most 99,999 and Add may not pass it; Take away at most what is to sell. Help "After this: N to sell." |
| Reason | select | no | Counted (default), Received, Damaged, Gift or sample, Correction. |
| Note for the log | text, up to 120 | no | "such as the batch or who counted". |

Toast "<product>, <variant>: +N, now M to sell." plus "Buyers can order it again." or "It shows as sold out.", with Undo (a Correction line "Undone").

**Low from** (drawer; submit "Save"): "Counts as low from", whole number 0 to 999, required; "0 turns the warning off for this variant." Toast "<variant> counts as low from N now."

**Expect a batch** (drawer; submit "Add the batch"): What it is (text up to 40, required, "Such as Kiln firing 49"); Arrives in (0 to 365 days, whole, default 7); Variant (select of the store's variants with "N to sell", required); Units (1 to 9,999, whole, default 12); note "One variant on each line here. A batch with many lines is read from a file with Import / Export." Toast "<name> is expected in N days." (or "today").

**Move stock** (drawer; submit "Move the units"). Sub: "What the store can sell stays the same; only where the units are changes." Store (All stores only; only stores with two places or more); From and To (places with their units); Find a variant (text up to 40); Variant (first 20 that fit, with "N here", "Nothing in <place> fits..."); Units (whole, 1 or more, at most what is in From, one message: "<place> holds N of it."). Toast "N × <variant> moved from A to B. What the store can sell stays the same. The stock log has a line for it." with Undo, which puts the units back and takes out its own log line.

**Add a place** (drawer; submit "Add the place"): Store (All stores only); Name (text up to 30, required, unique in the store, at most 6 places: "A store holds 6 places. More than that is the work of a warehouse plugin."); What it is (text up to 60). Toast "<name> is a place of <store> now. It is empty: fill it with Move stock." with Undo.

## Actions
- Count the shelf: count mode; the tab goes to All, 40 rows a page, an input per variant (not sets). Toast "Type what is on the shelf to sell. Only the rows you change are saved." Save refuses wrong numbers ("A count is a whole number from 0 to 99,999. N rows must be fixed."), says "No number was changed, so nothing is saved." when nothing changed, else writes one Counted line each ("Shelf count of <day>") with Undo. Cancel drops the typed numbers.
- Receive a batch: confirm "Receive <batch>?" listing its lines, the sold out variants it brings back and the buyers the CMS mailer will tell. Toast with Undo (Correction lines).
- Press a variant: drawer with Stock (to sell, held, on the shelf, on its way, low from, sold in 30 days, when sold out, buyers who wait), the parts of a set or where it is per place, Worth (cost of one, on the shelf at cost, price), Latest changes (6); buttons "Change the stock" and "Open the product".
- "Change the stock" on a set: "A set has no stock of its own. Change the stock of its parts: ...".
- Press a place: drawer (units, variants, share, the most of, note); "Move stock"; "Remove this place" (not the Shop; only when empty, else "Move the N units out of <place> first."), with Undo.
- Switches: "Email me when a variant gets low" (one email a day to the admins of the store with every variant that crossed its number) and "Take a sold out product off the site" (status stays Live; lists say "Off the site: sold out"). Toast each; press again to undo.
- Expect a batch on All stores: "Pick one store first: a batch goes to one store."
- Ask Automation (#3), only with the plugin on: "Suggest what to reorder" (comes back as batches marked "not ordered yet") and "Find what does not sell" (a note in the notification centre).
- Import / Export: SKU, Product, Variant, On the shelf, Held by orders, To sell, On its way, Low from, Place, Units in each place, Buyers who wait; an import finds a row by SKU or Barcode.

## States
- Loading: skeleton rows on first load and tab change.
- Nothing found: "No variant matches" ("Nothing is sold out" on that tab); with a search "Nothing fits "text". Try part of a name, an option like Moss or a SKU."; else "No variant is in this state right now."; "Show every variant" clears search, tab and mark.
- Pills: In stock (green), Low (amber), Sold out (red); grey for a product that is not live.
- Log empty: "Nothing of this kind moved yet."
- All stores: Store column, value in USD, batches and places of every store, log lines with their store.

## Live
- `commerce:<store>:stock`: numbers, pills, tiles, batches and a new log line.
- `commerce:<store>:orders`: a new order adds its log line and moves "held" and "to sell".
- `commerce:<store>:plugins`: the filter, place kinds and Ask Automation appear or leave.

## Rules
1. To sell = shelf minus what open orders hold, never below 0. On the shelf = to sell + held.
2. Held: orders new, on hold, packed or partly shipped (lines not sent), or awaiting payment and not shipped. Failed or canceled orders hold nothing. A line of a set takes and holds its parts: its quantity times the units of each part in one set.
3. Sold out at 0 to sell; low when to sell is at or under "Low from" (default 5). Sold out and Low count live products only, the same number as #29, #23 and the bell.
4. Every change is a `StockMove` with a reason; no number is edited in place. A variant holds at most 99,999.
5. A set has no stock: it sells min(parts to sell / units in the set), rounded down, and adds nothing to the sums. An order of a set holds nothing of its own, only its parts.
6. Moving changes where units are, never to sell. Each move writes one line in the log: "Moved N from A to B", who and when; its Undo takes out that line. An order takes from the Shop first. A store has at most 6 places; the Shop cannot be removed, another place only when empty.
7. Buyers wait only on live products set to "email" when sold out, and only while it is sold out. Receiving stock mails them "It is back" through the CMS mailer.
8. "Take a sold out product off the site" hides a live product when every variant is at 0, except a pre-order product.
9. A batch and a place belong to one store.

## Data
- Reads: `Variant`, `Product`, `StockLevel` (per `Location`), `Batch`, `StockMove`, `OrderLine` (held, 30 days), `BackInStockRequest`, `Location`, `Bundle` (sets), `SavedView`; the two switches through `MishkaCmsCore.Settings`.
- Writes: `StockMove` and `StockLevel`, `Batch` (create, received), `Location`, `SavedView`, the switches, low from on `Variant`.
- Aggregates: tiles and tab counts in one grouped aggregate over `StockLevel` by state; held as a sum over `OrderLine`; on its way as a sum over open `Batch` lines; buyers who wait as a count on `BackInStockRequest`.

## How to build it
- gervaz table on `Variant` with tabs and counts, filters as read arguments, `pagination` `:load_more` of 12, `url_sync`, `realtime` on stock and orders. Rows by stream, read async; one read `:stock_for_admin` loads levels, held and incoming in one query. Edit in the row (Low from, count inputs), saved views and head cards wait for #19. Count mode is a custom template.
- Forms in `:standard` mode in drawers. Receive and a count write many moves in one transaction; the "It is back" emails go by an Oban job with `MishkaCmsCore.Mail`; the daily low email by an Oban cron.
- Installer events: `commerce:stock:filters` (gets filter values, returns filters), `commerce:stock:locations` (returns place kinds), `commerce:stock:before_move` (may stop a change with a reason), `commerce:stock:ran_low`, `commerce:stock:came_back`.
- Automation trigger events: `commerce:stock:ran_low`, `commerce:stock:came_back`.
- Tests: arithmetic of rules 1 to 3; each form's limits; count save, wrong rows, Undo; receive and the emails; set stock; move keeps to sell; 6 place cap; views; two orders and the last unit; tenant isolation; permission denied.

## Depends on
- #5; #9 for orders that hold stock; pages #23, #27, #29, #30, #31, #55, #66.
- #19 (edit in the row, saved views, head cards), #22 (Ask Automation).

## Decisions taken in the design
- A count types what is free to sell, not the whole shelf.
- Low from is set per variant.
- A batch made here has one variant; a batch of many lines comes by import.
- Places are simple (Shop plus up to 5); bins are a plugin.
- The log mixes hand changes, moves between places and order lines.
- Open: the permission of the two switches (the same settings as #55).
- Open: "Holds them for 3 days" is fixed text; #55 sets the unpaid days.

## Done when
- [ ] Tiles, tabs and columns match rules 1 to 5 and the numbers of #29 and #23.
- [ ] Change, count, receive, move and add a place work with their checks and Undo.
- [ ] Receiving mails the buyers who wait.
- [ ] A new order moves held and to sell without a reload.
- [ ] A plugin filter and a place kind show; switched off, they leave.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
