Page: Live view: everything that moves in the shop, in one picture
---
Part of #13, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner and the team keep this page open on a busy day (a sale, a launch, a newsletter that just went out). It shows the last ten minutes of the shop as they happen: people on the shop, carts, payments by provider, orders moving through the steps of the store, emails, workflows, stock, parcels and returns. They follow one order step by step, see what left the shelf, and choose what rings their bell. Nothing here needs a reload, and nothing here is a number of its own: it reads the same orders, stock, carts and steps as every other page.

## Where it sits
- Menu: "Commerce" > "Overview" > "Live view".
- Route: `/admin/dashboard/commerce/live`. The followed order is in the URL (`?order=<id>`).
- Breadcrumb: "Commerce" (opens #23), "Overview" (opens #23), "Live view".
- Opens it: the Overview #23, "Live" on One order #27 (that order followed), the phone page #65.
- Opens from it: a line of an order follows it on the page, then "Open the order" opens #27; "Its lane in Fulfilment" opens #44 on that lane; "The steps" opens #28 on the next step; a map box opens its page when selected (a channel opens #23, Looking around #38, Open carts and At the checkout #40, a provider #36, a step #26 or #44 on its lane, Couriers #44, Returns #46, Stock #34 on its tab, Payouts #53, Emails #54, Mishka Automation #28); a store tile opens #62; the six rate tiles open #38, #40, #26, #23, #44, #23; a product opens #30; a shelf line opens #34 searched by SKU; "Overview" in the action bar opens #23.
- Permission: `admin:dashboard:commerce:order` shows the page.

## What it holds
1. Paused banner, when Live is paused in the top bar: "The picture stands still. Live is paused in the top bar. Orders still come in and wait there. Press Paused to see them."
2. Store tiles, only on All stores: one a store with its icon, people on the shop and open carts, sales today in its own money, orders today and the age of the last one.
3. Six rate tiles, each a link, the number ticks when it changes: On the shop now (visits in the last hour), Carts open now (at the checkout), Orders today (the last one ago), Sales today (change on the same hour a week ago), To send out (late or on hold, amber when any), Needs you (the count of the Overview's list, amber when any).
4. Card "The live map": "A buyer comes in on the left and the parcel leaves on the right. Press a box to follow only its lines and its events." Legend: Moving, Just now, Waits for you, Stopped. Five columns with headings:
   - Where they come from: one box a channel (search engines, typed the address, social, newsletter, blog of this site, other sites) with visits in the last hour and people here now.
   - On the shop: Looking around (visitors, on a product page), Open carts, At the checkout.
   - Paying: one box a payment provider switched on (last payment and its age, payments to look at, share of the payments or the number of stores).
   - The order steps: one box a step of the store's flow (#28), plugin and store steps included, with the orders at it and a note (late or on hold, next team). On All stores the steps of every store merge; a step of one store says "only in <store>".
   - After the sale: Emails (sent in ten minutes), Mishka Automation (when on; workflows on and runs in ten minutes), Stock (sold out, run low, or all on sale), Payouts (ready for the bank), Couriers (parcels on the road and their carriers), Returns (to answer).
   - Lines join the boxes; a line moves when something passed it in the last minutes. A box turns amber when it waits for a person and red when it stopped. A plugin box has a puzzle mark. A selected box dims the others and shows "Open". A chip "Only: <box>" clears it.
   - A note: the order steps are the ones of the store; a step added on Order flow shows here. The plugin point `commerce:live:boxes` ("a point of sale, a second warehouse or a marketplace it sells on").
5. Card "What just happened": "N lines in the last 10 minutes. Press a line of an order to follow it." A search "Search an order, a product or a word", kind chips with counts (All, Orders, Money, Stock, Parcels, Carts, Visitors, Emails, Plugins). Each line: age, kind chip, words, store (All stores), amount in its own money, a bell mark when it rang the bell. The newest slides in. Paging: "Showing N of M, the newest on top.", "Show N more" (12 a page, 10 on All stores), "Show the newest only". A foot: older than ten minutes, every line is kept in Activity; what rings the bell goes to the notification centre. The plugin point `commerce:live:events`.
6. Card "One order, step by step": number and buyer, store, items, total, way to pay; a state pill (Waits for: <step>, Late, On hold, Done, Refunded, Stopped: not paid); a clock bar to the target of the next step ("2 h left" or "40 min over"), with the sentence of the target; each step with done, waits, "within N h", plugin mark and the workflows that start there; "Its story so far" (six lines); links Open the order, Its lane in Fulfilment or All orders, The steps. Empty: "Press an event about an order. Its steps show here, with the time it has left."
7. Dark card "Sales, minute by minute": the total of the last 30 minutes and its order count, a pill comparing today with the same hour a week ago, 30 bars (this minute highlighted), and "Today so far <sales> in N orders."
8. Card "Looked at now": up to six products with views in the last hour, a bar, people now, in how many carts, and what is left to sell (Sold out, Runs low, N to sell). Link "Products".
9. Card "Off the shelf": up to six variants that left the shelf in the last hour, with SKU, age, pieces taken and what is left (None left, Only N left). Empty: "Nothing left the shelf in the last hour". Link "Stock".

## Tabs and filters
- Kind chips over the stream; a kind with no line falls back to All.
- Search over the words, the store name and the amount.
- A selected map box filters the stream to its lines; a step box also shows every line of the orders waiting at that step.
- The followed order: from the URL, else the first order line of the filter, else the newest order that did not fail.

## Forms
**What rings the bell** (standard form in a drawer; submit "Save"). Sub: your own choice, kept for you on every device; it goes to the notification centre of the CMS.

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| A payment fails or waits | toggle | no | On. A refused card, or an order that waits for a bank transfer. |
| A variant runs low or sells out | toggle | no | On. At the moment an order takes the pieces off the shelf. |
| A visitor searches and finds nothing | toggle | no | Off. |
| Every new order | toggle | no | Off. Good for a quiet shop. |
| A review under 4 stars | toggle | no | On. Only when the reviews plugin is on in a store of the view. |

Save keeps the choice for this person. Toast: "Saved. The marked lines of the stream ring your bell from now on." with Undo.

## Actions
- Press a map box: follow only it; press again or the chip to see everything. "Open" goes to its page.
- Press a line of an order: follow it in the card at the side. A line without an order opens a drawer: what happened, when, store, worth, a "Good to know" sentence for its kind, and "Open <its page>".
- Show more, Show the newest only.
- What rings the bell: the form above.
- Import / Export (#3): export only, the events of the view (Time, Kind, What happened, Store, Order, Amount).
- Nothing on this page changes an order, so there is no confirm and no Undo except for the bell choice.

## States
- Loading: skeleton tiles, an empty map frame and placeholder lines.
- Paused: the banner above; numbers stand still.
- Nothing in the window: "Nothing in the last ten minutes fits" with the reason (no line has the word, nothing happened at the box, no line of this kind) and "Show everything".
- Quiet provider: "Quiet for 10 min". No one at the checkout: "Nobody now".
- Store admin: one store, no store tiles.
- All stores: store tiles; sums in USD, each line in the money of its store; the steps of every store on one map.

## Live
- `commerce:<store>:orders`: new lines, step boxes, rate tiles, the followed order, the minute bars.
- `commerce:<store>:payments`: provider boxes, money lines, payouts box.
- `commerce:<store>:stock`: stock box, off the shelf, looked at now.
- `commerce:<store>:carts`: carts and checkout boxes, cart lines.
- `commerce:<store>:returns`: returns box.
- `commerce:<store>:plugins`: plugin boxes, plugin steps and plugin lines appear or leave.
- On All stores the page listens to the topics of every store. Live / Paused of #3 holds it still.

## Rules
1. The stream looks back ten minutes; older lines are only in Activity.
2. Every number here is the number of the page it opens: To send out equals To ship of #26, Needs you equals #23, Sales today equals #23, #25 and #26.
3. A step box counts the same orders as the lane of #44 after it.
4. A cart being filled is not a left cart; it becomes one after 30 minutes without a step.
5. Visits are counted without a cookie banner; no person is followed from one visit to the next.
6. The bell choice is per person, not per store.
7. A plugin switched off in a store removes its box, its steps and its lines.
8. Test orders are not in the stream.

## Data
- Reads: `Order`, `OrderEvent`, `OrderLine`, `FlowStep`, `StockMove`, `StockLevel`, `Cart`, `Return`, `Shipment`, `Product`, `Variant`; payments and the payout balance from `mishka_pay`; emails from the CMS mailer log; workflow runs from Mishka Automation; visits from the site counter (see Open).
- Writes: the bell choice as a per-user setting.
- Aggregates: the rate tiles from the shared aggregates of #23 (one read); step counts from the grouped count of #28; the minute bars from paid orders of the last 30 minutes.

## How to build it
- One LiveView of Commerce (custom template) fed by PubSub; the stream is a gervaz table in `:load_more` mode with stream rows, 12 a page.
- First load: one read of the window's events (a union over the event sources of the store, limited to ten minutes), one read of the shared tiles, the map counts async. After that only PubSub messages; no polling.
- The events reuse the Activity sources (`activity:sources`) so a line here and in Activity are the same record.
- Bell: `MishkaCmsCore.Notify.deliver/2` for each line that matches a person's choice; the choice is a per-user setting.
- Installer events: `commerce:live:boxes` (a plugin gets `%{site_id, boxes}` and returns a box with its column, name, value, note, tone and link); `commerce:live:events` (a plugin returns its lines with kind, words, amount and link, and may publish on the topic of the store).
- Tests: a new order appears in the stream, the step box and the tiles without a reload; pause holds everything; box filter and step filter; ten-minute window; tiles equal #23 and #26; a plugin step and a plugin box appear and leave; the bell rings only for the chosen kinds and only for that person; All stores merges steps; store isolation.

## Depends on
- #13; #9 (orders and the flow), #6 (payments), #8 (carts), #10 (parcels), #11 (returns), #5 (stock).
- Pages: #23, #26, #27, #28, #30, #34, #36, #38, #40, #44, #46, #53, #54, #62.
- #19 (load-more live table), #22 (workflow runs).

## Decisions taken in the design
- The stream window is ten minutes; Activity keeps the rest.
- The map has five fixed columns: come from, on the shop, paying, order steps, after the sale.
- A step of a store is a box of the map, in the store's own order.
- The bell is chosen per person on this page, with four kinds on by default and two off.
- One order can be followed at a time, with a clock to the target of its next step.
- Open: who counts visits, channels and product views (Commerce, the CMS, or a plugin); the page assumes the site counts them without third-party cookies.
- Open: "Every new order" as a bell kind; its note mentions a daily summary by email that no page sets up.

## Done when
- [ ] A test order placed on the storefront shows in the stream, the map and the tiles within a second.
- [ ] Pressing a box filters the stream, and pressing again clears it.
- [ ] Following an order shows its steps, its clock and its story.
- [ ] Paused holds the page still and shows the banner.
- [ ] The bell rings in the notification centre only for the chosen kinds.
- [ ] Every number matches the page it opens.
- [ ] A master on All stores sees the store tiles and the merged map.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
