Page: Overview: the whole shop on one page, arranged like the CMS dashboard
---
Part of #13, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The first page of Commerce. The shop owner sees today as it happens, how the shop does over a period, what waits on them, where buyers come from, where the money goes, what must ship and what sells. Every number opens the list it counts. Each person arranges the cards for themselves like the CMS dashboard: move, resize, hide, and add back from a card library, where plugins add cards too. It replaces the home and analytics pages of the shop platforms people know.

## Where it sits
- Menu: "Commerce" > "Overview", the page the group opens on. Under it: Live view #24, Reports #25.
- Route: `/admin/dashboard/commerce`. The lens and the chart range are in the URL.
- Breadcrumb: "Commerce", "Overview".
- Opens it: the menu, the breadcrumb of every Commerce page, "Overview" on #24 and #25, a needs line of the bell.
- Opens from it: Live view #24, Reports #25, Phone #64 (action bar); New order (the form of #26); today's sales opens #26 on Today; a needs line opens #27 (dispute, hold, part shipped), #47 (return), #58 (plugin update), #26 on Awaiting payment, or a drawer (sold out, left carts) that goes on to #34, #26 or #40; a stage of "From paid to delivered" and "N on hold" open #44 on that lane; a row of "Orders as they come in" opens #27 and "All N orders" opens #26; a stock line opens a drawer then #34 or #30; best and slowest sellers open #30, "All products" #29; a best buyer opens #49; a code opens a drawer then #52 or #51; "See the carts" opens #40; drawers go on to #37, #42, #35, #53, #46, #48 and #31; the Cloud card opens #63.
- Permission: `admin:dashboard:commerce:order` shows the page; each card is a widget with its own permission (see Rules).

## What it holds
Top to bottom.
1. Store cards, only for a master on All stores: one per store with name, host, currency, sales today and orders, "N to ship", "N low or sold out", on Cloud its plan and product use, a line with languages, provider and 30 day sales. Pressing one switches the page to that store ("Now showing <store>.").
2. Lens bar: "Show" Everything, Selling, Shipping, Money; "N cards hidden in Customize"; at the right a live dot "Live. Last order <number>, <total>".
3. Dark band "Today, live" with the date and time:
   - Sales today, big, a link to #26 on Today; the change against the same hour a week ago.
   - Bars hour by hour: today, this hour still counting (pulsing), and the same day a week ago as a ghost bar; hours 00:00 to 24:00.
   - Six vitals that tick when they change: On the site now (people looking around), Carts open now, At the checkout, Orders today (with the count in all), Visits that buy (today against the usual), To ship (on hold or the oldest paid, amber when an order is late).
   - Goal ring: "Goal for <month>", "<so far> of <goal>", "At this pace <amount> by <last day>, above the goal" or "N% of it". Pressing it opens the goal form.
4. Mishka Cloud card, only on Cloud and on the lens Everything or Money: plan name and price, products used of the limit with a bar, orders in 30 days (no limit), platform fee of 30 days, a note, "See the plans" or "Plan details" (a drawer of the plans, marked "Sample prices, not final", and the stores' use, then #63).
5. Card library, only in Customize: "Drag a card to move it, set its width or hide it from its handle, and add hidden cards back. Saved for you, not for the other admins." The hidden cards as chips; "Every card is on your Overview."; the plugin point `commerce:overview:cards`.
6. The cards, in a grid of six columns. Default order and width (of six): How the shop is doing 4, Needs you 2, From a visit to a paid order 4, Where buyers come from 2, Where the money goes 4, How buyers paid 2, From paid to delivered 4, Labels to print 2 (plugin Parcel labels), When buyers order 4, Where the parcels go 2, Buyers 2, Discount codes 2, Carts that were left 2, Orders as they come in 4, Stock watch 2, Best sellers 2, Slowest sellers 2, What buyers search for 2.
   - How the shop is doing: "Period before" switch, range 7 days, 30 days, 13 weeks, 12 months; five number chips (Sales, Orders, Average order, Visits, Visits that buy) each with its change; pressing one draws it. A line chart with the period before as a second line, a tooltip per point (value, before), numbered marks of events on the chart and their list, x labels ending "today, still counting", a tip line ("Best day: ... Against the period before, sales are up N%").
   - Needs you: "A buyer or money waits on each of these." and a pill "N open" or "all clear". Lines in this order: each dispute (6 days left), each late order (on hold, or partly shipped), each return asked for, plugins with an update (master only), sold out variants, orders waiting for payment, carts left. Four shown, then "Read more: N more wait". Empty: "Nothing waits on you. Orders are shipped, stock is fine and no buyer asks for anything." The plugin point `commerce:overview:needs`.
   - From a visit to a paid order: Visits, Saw a product, Added to the cart, Started the checkout, Paid; each with its count, share of visits and "N% leave here"; pressing a step opens where they left (three reasons with shares). Pill "N% of visits buy". Tip on the checkout step and "See the carts that were left".
   - Where buyers come from: a stacked bar and one row per channel (search engines, typed the address, social, newsletter, blog of this site, other sites) with visits, orders, buy rate, sales, share; "buys most often" on the best rate. A row opens its drawer.
   - Where the money goes: a waterfall over 30 days: Buyers paid, Refunds, Tax set aside, Delivery cost, Payment fees, Platform fee (Cloud only), Cost of goods, You keep; pill "You keep N%"; "Of every 100 <currency> a buyer pays" as a bar with its parts. Each column opens a drawer with all lines and a link (Returns, Tax, Shipping, Payments, Payouts).
   - How buyers paid: share and success rate per way to pay, Paid on the first try, Failed payments (and how many paid on a retry), Disputes open, two tiles Ready to pay out and Still pending (a drawer "Money on its way" by store), the next payout day. "Details" opens a table by method.
   - From paid to delivered: four stages To ship (to pick and to pack when the Warehouse plugin is on), Packed, On its way, Delivered, each a link to its lane of #44; "N on hold"; four speed facts (paid to shipped, on time, come back, returns waiting).
   - Labels to print (plugin point `commerce:overview:cards`, sample Parcel labels): paid orders with no label and the postage; "Buy and print N labels" with a confirm.
   - When buyers order: a heat map of weekday by hour over 30 days, the share of each day, the busiest hour outlined, a tip.
   - Where the parcels go: top countries with orders, days on the road and share; "And N more countries"; Details.
   - Buyers: a ring "N% come back", Buyers in all, New in 30 days, Worth over time; three best buyers; Details.
   - Discount codes: share of orders with a code; three codes with times used, sales with it, given away; "Given away in all".
   - Carts that were left: open value now and count, a bar of won back and reminded, Left in 30 days, Got the reminder, Won back; "See the carts and send the reminder".
   - Orders as they come in: the latest 7, columns Customer (avatar, name, number and age), Items, Store (All stores), Total (and payment), Delivery pill. "All N orders".
   - Stock watch: up to six variants low or sold out, with a bar to the warning level; "Every variant has more than 5 in stock."
   - Best sellers: the five live products sold most since the start, with a bar.
   - Slowest sellers: four live products with stock whose stock lasts longest, units sold in 30 days, on the shelf, money at cost held, "lasts N days"; note on the money held.
   - What buyers search for: the top words, searches, products found or "nothing found"; Details with "Add a product".

## Tabs and filters
- Lens: Everything, Selling, Shipping, Money. Each card belongs to one or more lenses (Needs you to all three). Customize shows every card whatever the lens.
- Chart range: 7 days, 30 days (default), 13 weeks, 12 months; the funnel and channels follow it. Money, payments, heat map, places, codes and carts are always 30 days.
- No search; the store switch of #3 changes every number.

## Forms
**Goal for <month>** (standard form in a drawer; submit "Save the goal"). Sub: what the store should sell this month, with shipping and tax.

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Sales this month | money, 1 to 999,999,999 | yes | Help names last month's sales. |

Save stores the goal of the store. Toast: "The goal for <month> is <amount> now." On All stores the ring is the sum of the stores' goals in USD and the form does not open: "Pick one store to change its goal."

**New order**: the form of #26. **Ask Automation**: "Explain this week in plain words", "What needs me today?", "Answer a question about the numbers"; each answer is a note in the notification centre.

## Actions
- Customize: shows the library and a handle on each card: move earlier or later (a toast at the ends), width 1/3, 2/3 or Full, hide (toast with Undo; Needs you cannot be hidden), drag and drop between cards and from the library. "Done" ("Your overview is saved."), "Reset" (back to the first order and widths, with Undo).
- Live view, Reports, Phone, Store details (a drawer of the store: address, currency, languages, direction, payments, prices and tax, orders in all) or, on All stores, "Stores of this install" (the plans drawer).
- New order; Import / Export (export of the overview's numbers: sales and orders by day, visits and funnel, channels, money, payment methods, countries, best sellers, stock watch).
- Every number, row and line only opens a page or a drawer; only the goal, the layout and Buy labels change data.

## States
- Loading: each card shows a skeleton and loads on its own.
- Empty store: zeros, flat bars, Needs you "all clear", empty stock watch line.
- A card that fails shows its own short error with Retry; the others stay.
- Store admin: one store; no store cards; the plugin update line is not shown.
- All stores: store cards, money in USD at today's rate (said in the head), rows name their store, the heat map uses each store's own time.

## Live
- `commerce:<store>:orders`: today's sales, hour bars, vitals, the goal ring, the pipeline, Needs you, the latest orders (a new one slides in), best sellers.
- `commerce:<store>:stock`: stock watch, sold out line. `commerce:<store>:carts`: carts vitals and card. `commerce:<store>:returns`: Needs you, speed facts. `commerce:<store>:payments`: How buyers paid, money tiles. `commerce:<store>:plugins`: plugin cards and the update line.

## Rules
1. Sales today, Orders today and To ship are the same numbers as #24, #25 and #26.
2. The pipeline counts with the lanes of #44; To ship is to pick plus to pack.
3. Needs you is the same list as the bell (`topbar:needs`) of #3.
4. Test orders, unpaid orders and full refunds are not in any number.
5. A layout (order, widths, hidden cards) is per person and never changes another admin's page.
6. Needs you cannot be hidden.
7. A goal is per store; All stores shows the sum and cannot be edited.
8. A card a person may not see (money cards without `admin:dashboard:commerce:payout`, stock without `stock`) is not drawn and not in the library.
9. The platform fee shows only on Cloud and only on payments Cloud moves.
10. A plugin switched off removes its card from the page and the library.

## Data
- Reads: `Order`, `OrderLine`, `Customer`, `Product`, `Variant`, `StockLevel`, `Cart`, `Return`, `Discount`, `DiscountUse`, `StoreProfile` (goal); fees, refunds, balance and payouts from `mishka_pay`; plugins and updates from mishka_installer; visits, channels and site searches from the site counter (see Open).
- Writes: the goal on `StoreProfile`; the layout through the widget settings of the CMS dashboard (per user); labels through the plugin.
- Aggregates: day and hour totals kept by an AshOban job, so each card is one read; Needs you in one read; the same aggregates serve #24, #25 and #26.

## How to build it
- Every card is a `MishkaCmsCore.Dashboard.Widget` on `dashboard:widgets`, with its permission, size, category (the lens) and pubsub. Arrange, hide and the card library use the customize mode of the CMS dashboard, made reusable in #20. Charts are Commerce components.
- Each card loads with `assign_async`; the latest orders are a stream of 7.
- Installer events: `commerce:overview:cards` (a plugin returns a widget descriptor; it lands in the library and on the page); `commerce:overview:needs` (a plugin gets `%{site_id, needs}` and returns lines with tone, words, age and link, also fed to `topbar:needs`).
- Automation: the three "Ask Automation" jobs above (#22).
- Tests: every number equals the page it opens; the lens hides the right cards; layout per user with Undo and Reset; Needs you cannot be hidden; goal per store and the sum on All stores; a test plugin card in the library; a switched-off plugin leaves no card; live insert of an order; All stores USD for a master only; permission hides money cards; store isolation.

## Depends on
- #13; #9 (orders), #6 (money), #5 (stock), #8 (carts), #11 (returns), #12 (buyers, codes), #16 (Cloud plan).
- Pages: #24, #25, #26, #27, #29, #30, #34, #40, #44, #47, #49, #51, #53, #58, #63, #64.
- #20 (customize mode as a reusable part), #22 (Ask Automation).

## Decisions taken in the design
- A dark "Today, live" band with hour bars against a week ago comes first, before any period chart.
- Four lenses filter the cards without changing the layout.
- Eighteen cards with set default widths in a six-column grid; Needs you is fixed.
- The chart has four ranges and draws one of five numbers, with the period before as a line.
- A monthly sales goal per store with a pace forecast.
- Open: the "money tiles" of #3 open a drawer "Money on its way" whose button opens #26, not #53; the drawer only names the Payouts page.
- Open: the source of the chart's event marks (a newsletter sent, a batch received, a code shared).
- Open: who counts visits, channels and searches; a channel drawer names a slot `commerce:overview:channels` that #3 does not list.

## Done when
- [ ] Sales today, orders today and to ship match #24, #25 and #26.
- [ ] The lens, the chart range and the number chips change the right cards.
- [ ] Customize moves, resizes, hides and adds back cards, per person, with Undo and Reset.
- [ ] Needs you lists every kind of waiting thing and shows "all clear" when none.
- [ ] A new paid order moves the band, the pipeline and the latest orders without a reload.
- [ ] The goal saves per store and the ring shows the pace.
- [ ] A plugin card appears in the library, and leaves when the plugin is off.
- [ ] A master on All stores sees the store cards and USD.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
