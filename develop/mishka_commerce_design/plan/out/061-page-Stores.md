Page: Stores: every store of the install, for its owner
---
Part of #16, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The owner of the install (a master of the CMS), often an agency, sees every store of the install on one page: its state, today's and the last 30 days' sales, what waits to ship, low stock, how far its set-up is, its people and plugins. From here they add a store with a short wizard, pause or open one, open the admin as one store, compare the stores, and, with the plugin Mishka Migration, bring a shop over from another shop platform. It replaces the "multi-store" or "organisation" pages of the shop platforms people know.

## Where it sits
- Menu: "Stores" under "Settings" (#55), shown to a master only.
- Route: `/admin/dashboard/commerce/stores`.
- Breadcrumb: "Commerce" (#23), "Settings" (#55), then "Stores".
- Opens from it: a store name, "Go on with the setup" and a bar of the comparison open #62; "Open the admin" sets the store switch to that store and opens #23; "Open Extend" opens #58; the shared cards open #58 (Plugins), #63 (Plan and usage), #55 (People, What happened); the toast after "Add a store" opens #62.
- Opens it: "All stores" on #55, #62 (breadcrumb), the phone pages #68 and #69.
- Permission: `admin:dashboard:commerce:store`, and the reader must be a master (`MishkaCmsCore.Accounts.Helper.master_user?/1`). A store admin gets the locked state.

## What it holds
1. Header line: "The install of <agency>: N stores, N open. A store is one site of the CMS with its own money, languages, payments and team."
2. Five tiles (money in USD at today's rate):
   - Stores: the count; on Mishka Cloud "N on Hosted store, N on Free", self-hosted "on your own server, as many as you like".
   - Open: the count; "N paused" or "none paused", and "N being set up".
   - Sales, 30 days: all stores, in USD.
   - Orders, 30 days: all stores; "about N a day".
   - People: people with a role in a store (a person in two stores counts twice).
3. Card "Every store of this install" with "Press a store to open it. Money in a row is the money of that store." and state tabs. One card per store:
   - Head: icon tile, name (link to #62), state pill, on Mishka Cloud a plan chip, a limit chip ("Close to N limits of the plan" amber, "At N limits of the plan" rose) and a next plan chip ("<plan> from <day>"); a line with address, what it sells, currency and languages.
   - Buttons on hover: "Open the admin" and "Pause" or "Open again" for an open or paused store; "Go on with the setup" and "Remove" for one being set up.
   - Seven figures for an open or paused store: Today (money in its currency, N orders), 30 days (gross, N orders), To ship ("paid and waiting" or "all sent"), Low stock (low and sold out, "to reorder" in amber or "all on the shelf"), Setup ("N of 7" with a bar, amber while open steps remain, "N steps still open" or "everything is done"), People ("with a role"), Plugins on ("of N installed").
   - A store being set up: a line that its address answers in a few minutes with its certificate and the steps open then, how it starts (empty; a copy of the settings of <store>: shipping, tax, emails and rules; or a shop coming over with Mishka Migration, with a dry run first), "Nobody can buy, and nothing is billed, until the checklist is done and you open it.", and "Setup 0 of 7".
   - While a shop is coming over: one row per run, "A shop is coming over to <store>", from where and which records, "passwords never come over", a "Running" pill and "Stop".
   - Without Mishka Migration on: "A shop on another shop platform comes over with the plugin Mishka Migration. It is switched off in every store." (or "It is not installed.") with "Open Extend".
   - The plugin point `commerce:stores:columns` (a number of its own for every store, such as visits or a review score).
   - Foot: on Mishka Cloud "each store has its own plan, on one bill: <month> so far $N, forecast $N on <day>. The lines are on Plan and usage."; self-hosted "a store costs nothing extra: it is one more site of the CMS, in the same database."
4. Card "Compare the stores" with a segmented control Sales in USD, Orders, Average order, Buyers: one bar per store (link to #62), scaled to the largest, its value and its share ("N% of the sales of 30 days"; for the average "above" or "under" the average of all; "Nothing yet" for a store being set up), and a line naming the leader and its share of the install.
5. Card "Of its own, in every store": Money, Languages, Payments, Shipping, Orders, Buyers and team, each with one line; "Nothing here leaks from one store to another: a client of an agency never sees another client."
6. Card "Shared by the whole install": Plugins (installed once, turned on store by store; #58), Plan and usage on Cloud or Versions and usage self-hosted (#63), People (users of the CMS with a role in each store; #55), What happened (one Activity of the CMS, filtered by store; #55).

Header actions (master only): Import / Export, "Bring a shop over" (only when Mishka Migration is on in a store), "Add a store".

## Tabs and filters
- State tabs with counts: All, Open, Paused, Being set up. Default All.
- No search: an install has few stores. The comparison control changes only block 4.
- Order: the stores of the install first, a store made with the wizard last.
- Empty tab: "No store is open" ("Every store is paused or still being set up."), "No store is paused" ("A paused store stays visible, with a buy button that says "Back soon"."), "No store is being set up" ("A store you add shows here until its checklist is done and you open it."); button "Show all stores".

## Forms
**Add a store** (wizard in a drawer; steps The basics, Money and language, Where to start, and The plan on Mishka Cloud; submit "Add the store", busy "Making the store…"). Sub: a store is one site of the CMS with its own money, languages, payments and team; it starts closed. Note: "Everything can be changed later, except the currency after the first order."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Name of the store | text | yes | Up to 40. Unique in the install: "A store with this name is already here." |
| Address | text | yes | Up to 60. A domain (`https://`, a path and a final dot are dropped): "A domain is needed, such as shop.example.com. Each part has letters and digits, and a hyphen only inside."; unique: "Another store already uses this address." Help on Cloud: Mishka Cloud points it and makes its certificate; self-hosted: the CMS makes the site and its certificate. |
| What it sells | text | no | Up to 60. Only for this page; buyers do not see it. |
| Currency | select | no | USD (default), EUR, GBP, JPY, AED, CAD, AUD. |
| Main language | select | no | English (default), Español, Français, Deutsch, 日本語, العربية, Italiano, Português. More on #39. |
| Start with | choice cards | no | An empty store (default; a checklist of 7 steps); A copy of the settings of a store (shipping zones, tax, emails, the order flow and rules; no products, orders, buyers or payment accounts); A shop from another shop platform (only when Mishka Migration is installed: "Mishka Migration is not installed. Install it under Modules, or start another way."). |
| Copy the settings of | select | when copy | The stores. The copy is made once. |
| It comes from | select | when from another platform | An export file (default), Its API, Spreadsheets. |
| Address of the old shop | text | when API | Up to 80; a domain: "The address of the shop is needed, such as oldshop.example.com." |
| File or link | text | when file or sheets | Up to 120; a `.zip`, `.csv`, `.xlsx`, `.json` or `.xml` file or an `https://` link. |
| Plan on Mishka Cloud | choice cards | Cloud only | Free or Hosted store (default), each with price, note and fee percent. The plan starts when the store opens. |
Save makes the store in the state "Being set up". Toast "<name> is added and being set up. Nobody can buy there yet." with Undo and "Open it" (#62).

**Bring a shop over** (wizard in a drawer; steps From where, What comes over, Try it first; submit "Go on", busy "Reading the old shop…").
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Into the store | select | yes | Stores where Mishka Migration is on. |
| It comes from | choice cards | no | An export file (default), Its API (a read-only key is enough), Spreadsheets (one sheet each for products, customers, orders; the plugin has templates). |
| Address of the old shop | text | when API | Up to 80; a domain. |
| File or link | text | when file or sheets | Up to 120; same check as above. |
| What comes over | multi choice | yes | Products, Photos, Customers, Orders as history, Discount codes, Redirects from the old addresses; all ticked. "Pick at least one kind of record." |
| Dry run first | toggle | no | On. Reads the old shop and says what would be made; nothing is saved. |
Infos: orders come as history (nothing charged or sent again); redirects keep old links working; "Passwords never come over. Every buyer sets a new one at the first sign-in, with a link sent to their email."; what does not fit waits for a decision. With the dry run a drawer "Dry run: what would be made" lists the count per kind and how many need a decision, says nothing in the store is overwritten, and offers "Bring it over now" or "Change the choices". With Migration on in no store: toast "Mishka Migration is on in no store. Switch it on for a store under Extend first." with "Open Extend". Starting: toast "The shop is coming over to <store>. It goes on in the background: the notification centre of the CMS tells you when it ends."

## Actions
- Pause: confirm "Pause <store>?" with the paid orders still sent as usual. Toast "<Store> is paused. Nobody can buy until you open it again." with Undo. Open again: no confirm, toast with Undo.
- Open the admin: sets the store switch of the CMS (`AdminSite`) to the store and opens #23.
- Remove (being set up only): confirm "Remove <store>?" ("It was never opened, so nothing is lost: no order, no buyer, no product. Its address is free again."). Toast with Undo.
- Stop a shop coming over: confirm ("What is already made stays in the store. The rest is not brought over, and you can start again later."). Toast "The shop stopped coming over. What was made stays."
- Import / Export: the shared form of #3, columns Name, Address, State, Plan, Currency, Languages, Sales of 30 days, Orders of 30 days, Setup, People, Plugins on; an import finds a row by Address or Id.
- Every action needs a master and `admin:dashboard:commerce:store`.

## States
- Loading: skeleton tiles and store cards.
- Locked (store admin): "Only the owner of the install sees every store", "A master user of the CMS sees all stores here, adds a store and pauses one. You are signed in as an admin of <store>, so you see that store and nothing of the others.", buttons "Settings of <store>" (#55) and "Back to the overview" (#23), and three lines (Your store, Your team, Another store).
- Pills: Open (green), Paused (amber), Being set up (blue); Running (shop coming over).
- Cloud chips: plan, limits (amber near, rose at a limit), next plan.
- Error: a card that fails shows its error line with Retry.

## Live
- `commerce:<store>:store` of every store: made, ready, paused, opened, closed, a plan limit near; moves the cards, the pills, the tiles and the tabs.
- `commerce:<store>:orders`: Today, 30 days, To ship, the totals and the comparison.
- `commerce:<store>:stock`: Low stock. `commerce:<store>:plugins`: Plugins on, the "Bring a shop over" button.

## Rules
1. Only a master sees the page; a store admin sees no data of any store here.
2. A store is one site of the CMS; its name and its address are unique in the install.
3. A new store starts closed ("Being set up"): nobody can buy and nothing is billed until its checklist is done and it is opened.
4. The currency cannot change after the first order.
5. A copy of settings copies shipping, tax, emails, the order flow and rules once; never products, orders, buyers or payment accounts.
6. Only a store that was never opened can be removed.
7. A shop brought over never overwrites a record that exists; conflicts wait for a decision; passwords never come over; orders come as history.
8. Totals of all stores are in USD at today's rate; a row is in its own currency.

## Data
- Reads: the CMS sites, `StoreProfile` (paused, plan), `Order`, `Customer`, `StockLevel`, `Product`, `ShippingZone`, `ShippingRate`, providers from `mishka_pay`, people per store from `UserPermission`, plugins per store from mishka_installer, the bill from the limits module of #16, runs of Mishka Migration.
- Writes: a CMS site and its `StoreProfile` (new store), a copy job of settings, `StoreProfile` (paused), removal of a store never opened, a Migration run.
- Aggregates: one grouped read by store through `:master_read` gives today, 30 days, orders, to ship, low stock, buyers (the same numbers #62 and #23 show); the set-up steps as on #62.

## How to build it
- Shape (#3): gervaz table over the stores, card shape on every width (cards wait for head cards above a table in #19); a gervaz form in `:wizard` mode for "Add a store"; "Bring a shop over" is a wizard of the plugin Mishka Migration opened here.
- The page refuses a non-master before any read. Rows by a stream; one aggregate for all stores; the comparison reuses it. About four queries a load.
- Making a store: a CMS site (core, #20), the store profile, then an Oban job for the copy; each act an Activity entry. Copy and migration tell the owner through `MishkaCmsCore.Notify.deliver/2`.
- Plugin point `commerce:stores:columns`: a plugin gets the store ids and returns one figure per store (label, value, note).
- Proposed events by the rule of #3: `commerce:store:before_create` and `commerce:store:created`; pause and open use the events of #62. Migration uses `commerce:io:before_import` of #18.
- Tests: master only and locked state, unique name and address, domain check, each start choice, copy copies only settings, store starts closed, remove only when never opened, pause with Undo, USD totals, state tabs and empty states, migration with and without dry run, stop keeps what was made.

## Depends on
- #16; #18 for bringing a shop over; #6 for providers.
- Pages: #23, #55, #58, #62, #63, #68, #69.
- Needs: #19 (cards and head cards above a table), #20 (core: make a site and its certificate from an extension).

## Decisions taken in the design
- Stores are cards with seven figures, not a plain table.
- A new store always starts closed with a checklist of 7 steps.
- A new store can start empty, from a copy of another store's settings, or from another platform.
- Bringing a shop over is the plugin Mishka Migration, never part of Commerce, with a dry run on by default.
- The comparison is in USD at today's rate.
- Open: the source of the daily exchange rate.
- Open: how the CMS makes a new site and its certificate from an extension, on an own server and on Mishka Cloud, is a need of #20.
- Open: import of the store list is offered by the shared form; what an import of stores does is not decided.

## Done when
- [ ] A master sees every store with its figures; a store admin sees only the locked card.
- [ ] The wizard makes a closed store in each of the three ways; the name and address checks work.
- [ ] Pause, Open again and Remove work with Undo and the pill changes on #62 too.
- [ ] The totals and the comparison match the store rows.
- [ ] With Mishka Migration on, a dry run lists what would be made and the run can be stopped.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
