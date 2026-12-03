Page: Reports: every number as a table to save, send and export
---
Part of #13, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner and the accountant answer a question with one table: what sold, where, to whom, through which channel, how buyers paid, where the money went and what tax was charged. They pick a ready report, change what it counts and how it is split, then save it, send it by email on a schedule or export it. It replaces the analytics pages and the paid report apps of the shop platforms people know, and it counts the same orders as the Overview and Orders.

## Where it sits
- Menu: "Commerce" > "Overview" > "Reports".
- Route: `/admin/dashboard/commerce/reports`. The report, the split, the count, the rows shown and the range are in the URL (`?report=prod&split=country&range=7`).
- Breadcrumb: "Commerce" (opens #23), "Overview" (opens #23), "Reports".
- Opens it: "Reports" in the action bar of the Overview #23, the menu.
- Opens from it: "Overview" in the action bar opens #23; the link under the tax report and "Tax rules" open Tax #37; the link under the money report and "Payouts" open #53; the funnel's link opens Abandoned carts #40; the searches' link opens Storefront #38; a plugin report opens One plugin #59.
- Permission: `admin:dashboard:commerce:order` shows the page. The money and tax reports and "For the accountant" need `admin:dashboard:commerce:payout`.

## What it holds
Two columns.
1. Left card "Ready reports": "Each one is a saved choice of what to count and how to split it. Open one and change it." Three groups, each report a row with an icon, a name and a line:
   - Sales: Sales by day; Sales by store (All stores only, in USD); Best sellers; Sales by country; Where the buyers came from; Days of the week.
   - Buyers: Best buyers; Discount codes; From a visit to an order; Searches on the site.
   - Money: Where the money goes; Ways to pay; Tax collected, by country.
   - "Saved here": the reports saved by a person, each a chip with a remove button. Empty: "None yet. Change "Count" or "Split by" in a report and press "Save this report"."
2. Main card: the report name ("..., changed" when the split, count or rows differ from the ready one), its line, and the range switch 7 days or 30 days.
3. For a table report, a toolbar: Count (Sales, or Orders, Units or Uses as the split decides), Split by (Day, Day of the week, Product, Country, Where the buyer came from, Way to pay, Buyer, Discount code, and Store on All stores), Show (5 rows, 10 rows, All rows), the plugin point `commerce:reports:splits` ("a way to split of its own"), "Save this report" when the choice is not saved yet.
4. Four tiles. Table reports: Sales and Orders with the change to the days before, Average order ("was ..."), Visits that buy with the visit count. Each other report has its own four (see Tabs and filters).
5. A bar chart for the day and weekday splits, one bar a row, labels at the start, middle and end.
6. The table, columns: the split name, Sales, Orders (or Units, Uses), Share of sales (or of orders) with a bar, and for days "To before" (the change to the same day of the period before, green up, red down). A total row: "Total", or "Total of all N rows" with "The first N are shown." (or "The last N" for days); for buyers "These N buyers" with "Of $X in all."
7. A foot line with an info icon and a link where the report has one. Table reports: "The same orders as the Overview and the Orders list count. Test orders, unpaid orders and refunds in full are left out." plus, on All stores, "Money of every store is in USD at today's rate."
8. Right card "On a schedule": "A report as a file, by the mailer of the CMS." with Add; one switch a schedule with its name and "Every Monday at 08:00 · Excel · to 2 people of the store" (" · paused" when off). When Automation is on in the store: "A report can also be a step of a Mishka Automation workflow".
9. Right card "For the accountant": "The N days up to today" (all stores in USD); Tax collected, Refunds sent back, Provider fees, Platform fee of Mishka Cloud (only on Cloud), Discounts given; buttons "Tax by country", "Tax rules", "Payouts".
10. Right card "Reports from plugins": one link a report a switched-on plugin adds (samples: stars by product, time to shelf pick, ledger lines, points given and spent). Empty: "No plugin of this store adds a report now." The plugin point `commerce:reports:kinds`.

## Tabs and filters
- Range: 7 days or 30 days (default 30). Every number of the page follows it.
- Ready reports set a default split: day, product, country, channel, weekday, buyer, code, pay, store.
- Rows: a time split keeps time order and shows the last N; any other split sorts by the counted value and shows the first N.
- Four reports are not tables of a split and have their own columns and tiles:
  - From a visit to an order: steps Visits, Saw a product, Added to the cart, Started the checkout, Paid; columns People, Of the visits, Kept from the step before; tiles Visits, Paid, Carts left (with carts won back after a reminder), Payments that failed. Total "Of 100 visits ... end in a paid order."
  - Searches on the site: the most typed words; columns Searches, Products found, Share of the searches; a word that finds nothing is marked "No result". Tiles Searches, Found nothing, Visits, Visits that buy.
  - Where the money goes: What buyers paid, Discounts given, Refunds, Tax collected, Delivery paid to carriers, Fees of the payment providers, Platform fee of Mishka Cloud (Cloud only), Cost of the goods; total "What you keep" with its share. Tiles Buyers paid, You keep, Fees, Refunds.
  - Tax collected, by country: columns Tax collected, Orders, Share of the tax; tiles Tax collected, Of what buyers paid, Refunded tax, Countries.
- Saved reports are the saved views of #3, keyed on report, split, count and rows.

## Forms
**Send a report on a schedule** (standard form in a drawer; submit "Save the schedule", busy "Saving…"). Sub: the mailer of the CMS sends the file; the run is listed in Activity.

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Report | select | yes | The ready reports; starts on the open one. |
| When | select | yes | Every day at 08:00, Every Monday at 08:00 (default), On the 1st of the month. |
| As | select | yes | The first three file formats of the shared Import / Export form (Excel default). |
| To | text, up to 120 | yes | "One or more email addresses, with a comma between them." Help: people outside the admin can get it too, only the file is sent, no sign-in. |

Save adds the schedule, on. Toast: ""<report>" will be sent: every monday at 08:00, to 2 people." with Undo.

**Save this report**: the "Save this view" form of #3 (name up to 32, unique; only me or every admin of the store).

## Actions
- Pick a ready or saved report; remove a saved one (toast with Undo; the rows stay).
- Range, Count, Split by, Show: change the table at once.
- Send on a schedule (action bar and "Add"): opens the form. A schedule switch pauses or resumes it, with Undo: "Nothing is sent until you turn it on."
- Tax by country: opens the tax report, or says the table above is it.
- Ask Automation: "Answer a question about the numbers" (a new report as a draft, with the rows it used) and "Write the weekly summary" (a draft email to the people named).
- Import / Export (#3): this report, columns as the table shows them.
- Permission to add or change a schedule: `admin:dashboard:commerce:settings`.

## States
- Loading: the tiles, the chart and the table show skeletons on a range or report change.
- Empty store: zeros, flat bars, "No discount" as the only code row.
- A variant with no cost counts cost 0; the money report says "what you keep" is then too high.
- Store admin: the store's numbers in its currency; no Store split.
- All stores: the stores together in USD, "Sales by store" in the list, a Store split, product and buyer rows name their store.

## Live
- `commerce:<store>:orders`: today's row, the tiles and the totals move when an order is paid or refunded.
- `commerce:<store>:payments`: the money report and the accountant card.
- `commerce:<store>:plugins`: plugin reports and splits appear or leave.

## Rules
1. A report counts the same orders as #23 and #26: test orders, unpaid orders and full refunds are left out.
2. Sales today is the same number on #23, #24, #25 and #26.
3. "To before" compares each day with the same day of the period before; the tile change compares the whole range with the same length before.
4. Share is the row's value divided by the whole, over every row, not only the rows shown.
5. Money on All stores is in USD at today's rate, and said so.
6. Tax rates come from the provider's tax service per order; the tax table is what was charged, not advice.
7. Visits are counted by the site itself, without a cookie of another company; a buyer who said no to counting is not in the first two funnel steps.
8. A scheduled file goes by the store's own mail provider; addresses must all be valid.
9. A saved report keeps the choice, not a copy of the rows.

## Data
- Reads: `Order`, `OrderLine`, `Customer`, `Discount`, `DiscountUse`, `Cart` (left and won back), `Variant` (cost), `SavedView`, `ReportSchedule`; refunds, fees, platform fee and tax from `mishka_pay`; visits and site searches from the counter of the site (see Open).
- Writes: `SavedView`, `ReportSchedule`.
- Aggregates: one grouped aggregate per split over paid orders in the range, kept by AshOban per day so a report is one read; the money lines in one aggregate; the funnel from the day counters.

## How to build it
- Custom template for the report list, the tiles and the chart; the report itself as a gervaz table fed by a read with the split, count and range as arguments. Export and saved views wait for #19.
- One read for the tiles and one for the table; the chart reuses the table rows. The right column loads async.
- Schedules: an AshOban trigger on `ReportSchedule` builds the file and sends it with `MishkaCmsCore.Mail` (attachment needs #20); the run shows in Activity.
- Installer events: `commerce:reports:splits` (a plugin gets `%{site_id, splits}` and returns a split with its label and its grouping read); `commerce:reports:kinds` (returns a report with its name, columns and read).
- Automation: a step type "make a report file" for workflows; the "Ask Automation" jobs above.
- Tests: totals equal #23 and #26 for the same range; test orders left out; share over all rows; 7 and 30 day changes; each split; saved report round trip; schedule validation and delivery by the store's mailer; All stores in USD for a master only; store isolation; permission hides money reports.

## Depends on
- #13; #9 for orders, #6 for fees and tax, #12 for discounts and buyers, #8 for carts.
- Pages: #23, #26, #37, #38, #40, #53, #59.
- #19 (export, saved views), #20 (mail attachments), #22 (Ask Automation).

## Decisions taken in the design
- Every report is a saved choice of count and split; there is no report builder beyond these three controls.
- Only 7 and 30 day ranges here.
- Twelve ready reports in three groups, plus "Sales by store" on All stores.
- Schedules send a file, not a link that needs a sign-in.
- "Where the money goes" ends at what the store keeps, after cost of goods.
- Open: where visits, the funnel steps and site searches are counted (a counter of the site or of the CMS); the page assumes the site counts them without third-party cookies.
- Open: the Overview offers 90 and 365 days on its chart; this page only 7 and 30.

## Done when
- [ ] Each ready report opens with its split, tiles and foot line.
- [ ] Count, Split by and Show change the table, and the totals stay over every row.
- [ ] A changed report can be saved, picked again and removed.
- [ ] A schedule mails the file by the store's mailer and can be paused.
- [ ] Sales of today match #23, #24 and #26.
- [ ] A master on All stores sees USD and the Store split.
- [ ] A plugin adds a report and a split; switched off, both leave.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
