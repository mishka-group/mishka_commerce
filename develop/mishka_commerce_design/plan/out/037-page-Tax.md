Page: Tax: tax by the provider's tax service, and what the store adds
---
Part of #6, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner sees where the store collects tax, how close it is to the sales line of each place it watches, and what a cart is charged. They choose whether prices hold the tax, start collecting in a new place, ask business buyers for a tax number, and take a tax report for the tax office. Commerce keeps no tax tables: the tax service of the payment provider answers for each cart, as the "tax" settings of the shop platforms people know do with their own engines.

## Where it sits
- Menu: "Tax" under "Payments" (#35).
- Route: `/admin/dashboard/commerce/tax`.
- Breadcrumb: "Commerce" (#23), "Payments" (#35), then "Tax".
- Opens from it: "Open the provider" opens #36 on the provider of the tax service; "Customers" opens #48; "Products" opens #29.
- Opens it: the menu, the tax links of #25, #27 and #49, the set-up steps of #62, the phone page #68.
- Permission: `admin:dashboard:commerce:payment`.

## What it holds
1. Store pick (`<storepick/>` of #3) for a master in All stores. The page works on one store.
2. Head line: "Collected in N places, inside the prices." (or "added at the checkout", or "Nothing is collected yet.") then "Worked out by <tax service> for each cart."
3. An alert, only when a watched place that does not collect is at 85% of its line or more: "<place> is at N% of its line", "Sales there were <amount> in 12 months; the line is <amount>. At this pace the store passes it in about 5 weeks. Start collecting before that.", button "Collect in <place>".
4. Four tiles: Tax collected in 30 days (with "kept apart from the sales", "no place collects yet", or "about <amount> more a month from <places> from now on" after a new place), Places that collect (count, their names or "none yet, home is <place>"), Prices show ("With tax" or "Without tax"), Closest line (percent and place, red at 85% or more, amber below, "None").
5. Card "Where <store> collects tax": the home note, then a table with the columns Place (code and name), Tax (its name, such as VAT), Rate, Number (the tax number, masked, or "not added yet"), State ("Registered" green, "Just started" amber). Empty: "No tax is added to any order right now" ("The store sells under the line of every place it watches."). A line: "The numbers and rates here are samples. Ask your accountant where the store has to register."
6. Card "Lines to watch" (only when the store watches places), pill "Watched by <tax service>": one row a place: name, "N% when it counts", a bar of sales against the line ("<sold> of <line>"), the percent and "<amount> to go" or "collecting", and "Collect here" or a "Collecting" badge. Counted over the last 12 months. Bar colour: green when collecting, red at 85% or more, amber from 40%, otherwise neutral.
7. Card "What a cart is charged": a place switch (home, the first watched place, one place abroad), then Items, Delivery, "Tax, N%" (or "None"; "already inside the lines above" when prices hold it), "The buyer pays" in bold, and one sentence why.
8. Card "How it is worked out", pill with the service name: three steps (The address: sent down to the postcode; The kind of product: each line carries it; The answer: the service sends rate and amount for each line and Commerce writes it on the order), "Open the provider", slot `commerce:tax:services`.
9. Card "Prices and tax": a switch of two ("Tax is inside the prices", "Tax is added at the checkout"), a note with a sample price, and two switches.
10. Card "Business buyers": two switches, a line "N buyers of <store> are marked "no tax" now." and "Whether a tax number takes the tax off is decided by <service> for each cart, not by Commerce.", slot `commerce:tax:buyers`.
11. Card "Kinds of product": one row a tax kind (name, what it covers, "N products"), link "Products"; a tip when a store's products may need another kind.
12. Card "For the tax office": Filed (such as "Every 3 months" or "Nothing to file"), This period so far, Next filing, Kept for ("7 years, with each order"), and the button "Tax report for a period".

## Tabs and filters
- No tabs or filters. The place switch of card 7 changes only that card.
- Export (`<io1/>`, export only, also behind "Tax report for a period"): "this tax report", columns Place, Tax, Rate, Sales, Taxable, Collected, Refunded, Orders.

## Forms
**Collect in a new place** (standard form in a drawer; submit "Collect here"). Sub: "For <store>. The tax service works out the rate for each address."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Place | select | yes | The watched places that do not collect yet, as "<place>, N%". |
| Tax number, if you have it | text | no | Up to 30. Only letters, numbers, spaces, dots and slashes. "Can be added later." |
An info line: other places are added by the tax service when the store starts selling there. With no place left the form holds only "The store collects in every place it watches. A new place shows up here when the store starts selling there." Save starts collecting there. Toast: "Carts sent to <place> now get N% tax." with Undo.

**Switches** (store settings; toast "<title>: on now." or "off now." with Undo):
| Switch | Default | What it does |
| --- | --- | --- |
| Tax the delivery too | on | Delivery is taxed as the items are. |
| Say it next to the price | on when prices hold tax | "Tax included" or "Plus tax" under the price on the product page. |
| Ask business buyers for their tax number | off | A checkout field for a company buyer; format checked for the buyer's country; printed on the invoice. |
| Charge no tax to buyers marked "no tax" | on | A buyer is marked on #49 with the reason. Off: every buyer pays the tax of their place. |

## Actions
- Collect here (a row) and the alert button: confirm "Collect tax in <place>?" ("From now on a cart sent to <place> gets N% tax added at the checkout. You still have to register with the tax office there: <service> can file that for you. Orders that are placed do not change."). Toast "Carts sent to <place> now get N% tax." with Undo.
- Prices switch: no confirm; toast "Prices now hold the tax. The total at the checkout does not grow." or "Prices are now without tax. It is added as a line at the checkout." with Undo.
- Open the provider, Customers, Products: open their pages.
- Tax report for a period: the export form.
- All need `admin:dashboard:commerce:payment`.

## States
- Loading: skeleton tiles and cards.
- No place collects: the green empty line of card 5; "Lines to watch" hidden when nothing is watched.
- Pills: Registered (green), Just started (amber), Collecting.
- Error: a failed answer of the tax service shows a short line on card 7 and leaves settings as they were.
- Store admin: their store only. All stores: the master picks the store; each store has its own service, places and money.

## Live
- `commerce:<store>:plugins`: a tax plugin switched on or off adds or removes its slot parts.
- The other figures are read on load; #3 lists this page under no other topic.

## Rules
1. Commerce stores no rate table. Every cart's tax comes from the tax service through `mishka_pay` and is written on the order.
2. Prices with tax: tax = (items + delivery when taxed) × rate / (100 + rate), and the total does not grow.
3. Prices without tax: tax = (items + delivery when taxed) × rate / 100, added as a line.
4. A parcel that leaves the country carries no tax of the store; with prices that hold tax, the items are shown at price / (1 + home rate / 100).
5. A watched place turns red at 85% of its line and amber at 40%; lines count the last 12 months of sales there.
6. Starting to collect changes only new carts; placed orders keep their tax.
7. Whether a tax number removes the tax is the service's answer, not a rule of Commerce.
8. Tax amounts, registrations at the provider and the report figures are read from `mishka_pay`, never kept as a second truth.

## Data
- Reads: `TaxRegistration` (place, tax number, state), the tax settings, registrations and calculations of `mishka_pay` (`MishkaPay.TaxSettings`, `MishkaPay.TaxCalculation`), `Order` (tax collected, 30 days and the period), `Product` (tax kind counts), `Customer` (count marked "no tax"), `StoreProfile` (prices with tax, the switches).
- Writes: `TaxRegistration` and the provider's registration through `mishka_pay`; `StoreProfile` keys through `Settings.define/3`; the tax mode of prices (`tax_behavior` `:inclusive` or `:exclusive`).
- Aggregates: one sum of collected tax over 30 days; one count of products per tax kind; one count of buyers marked "no tax" (the number #48 and #49 show).

## How to build it
- Shape: standard gervaz form of switches; the registrations are a gervaz table; the watch lines and the cart card are a custom template.
- Reads by `assign_async`: registrations and watch lines (one `mishka_pay` read, cached for a short time), the cart answer on each switch of card 7 (`calculate_tax/1` of `mishka_pay`, never `record_tax`), the counts. About four queries plus one provider read.
- Installer events: `commerce:tax:before_calculate` (stage #6) runs before the service is asked; a plugin may change the lines or refuse with a reason. Plugin points `commerce:tax:services` (another tax service, or fixed rates for a place the service does not know; gets `%{site_id, address, lines}`, returns lines with rates) and `commerce:tax:buyers` (another tax number check, or a rule for who pays no tax; gets `%{site_id, customer, tax_number}`, returns `:taxed` or `{:exempt, reason}`). A point that cannot run refuses the calculation, as #1 says.
- The tax report is an Oban job that writes a private file and tells the admin through `MishkaCmsCore.Notify.deliver/2`.
- Tests: inclusive and exclusive arithmetic with and without taxed delivery; abroad with prices holding tax; start collecting and Undo; tax number format check; the 85% and 40% thresholds; empty states; provider sandbox truth test for a cart answer; a master picks a store.

## Depends on
- Stage #6; `mishka_pay` tax delegation (#21 if a part is missing); #36 for the provider.
- Pages: #35, #36, #29, #48, #49, #25, #27, #62, #68.

## Decisions taken in the design
- Commerce keeps no tax tables; the provider's tax service answers.
- The page warns at 85% of a line and suggests collecting before it is passed.
- "Collect here" asks once; registering with the tax office stays the owner's job.
- Delivery is taxed by default.
- Business tax numbers are off by default.
- Open: the watch lines, thresholds, rates and filing lines are samples; say which come from the service and which the store types.
- Open: "about 5 weeks" in the alert is fixed; it must be worked out from the pace of sales.
- Open: the kinds of product list is read only here; say where a store adds a kind.

## Done when
- [ ] The cart card gives the right total for home, a watched place and abroad, with prices with and without tax.
- [ ] Collecting in a new place changes new carts only and Undo stops it.
- [ ] The alert shows at 85% and opens the confirm.
- [ ] The tax number field appears at the checkout when switched on and its format is checked.
- [ ] The tax report exports the period with the named columns.
- [ ] A store admin sees only their store; a master picks one.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
