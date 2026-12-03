Page: One store: one store: its state, its set-up steps, its people
---
Part of #16, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The owner of the install (a master of the CMS) opens one store of the install and sees, on one page, how far its set-up is, what it sold, what it uses of its plan, who works in it and which plugins are on. It is also the one place where a store is paused, closed, moved between Mishka Cloud and an own server, or removed while it is still being set up. It replaces the "store details" page of the multi-store shop platforms, with the set-up checklist and the danger buttons on the same page.

## Where it sits
- Menu: no entry of its own. It lights "Settings > Stores".
- Route: `/admin/dashboard/commerce/stores/:id`.
- Breadcrumb: "Commerce" (#23), "Stores" (#61), then the store name.
- Opens from: a row of Stores (#61); the store name on Plan and usage (#63); the "One store" screen of the phone (#69).
- Opens from it: each set-up step opens its page for this store (Products #29, Shipping #42, Payments #35, Tax #37, Storefront #38, Emails #54, Orders #26); a usage row opens Products #29, Settings #55, Emails #54 or Developers #60; "Plan and usage" opens #63; "Modules" opens Extend #58; "Languages" opens #39; "Settings" opens #55; "Open the admin as this store" opens Overview #23 with this store picked.
- Permission: `admin:dashboard:commerce:store`, and the reader must be a master (`MishkaCmsCore.Accounts.Helper.master_user?/1`). A store admin sees the locked state below.

## What it holds
1. Paused banner, only while the store is paused: "<Store> is paused: nobody can buy", the line "Visitors can look at the products. The buy button says "Back soon". Orders already placed go on as usual." and the button "Open again".
2. Head card: the store icon tile, the name, the state pill, a plan chip (on Mishka Cloud the plan name and its monthly price; on an own server "Self-hosted"), the address as a button that copies it, what the store sells, chips (currency code and name, the languages, the number of people, and on Mishka Cloud the next plan with its day when one is chosen), and "Setup N of 7" with one dot per step (green when done).
3. Four stat tiles, only for an open or paused store:
   - Today: sales since midnight of the store day, "N orders so far".
   - Last 30 days: gross sales, "N orders".
   - Orders in all: the lifetime count, "N paid and waiting to ship" or "nothing waits to ship".
   - Buyers: customers with an order, "N products on sale".
   For a store being set up a card "No numbers yet" says the numbers start with the first order and where the content comes from (a copy of another store, an import from WooCommerce through Mishka Migration, or empty).
4. Card "The setup, step by step", a pill "N of 7" (amber while a step is open, green when all are done), then seven rows, each with a ring or a green check, the title, a note and a button ("Open" when done, "Finish it" when not):
   - Add a product: done when a product is on sale; note "N products on sale".
   - Say where you deliver: done when the store has a zone and a rate; note "N zones, N rates".
   - Connect a way to be paid: done when a provider is connected; note the provider names.
   - Check the tax: note "Prices include tax" or "Tax is added at the checkout".
   - Put the shop on a page: note "Shop pages made, in the page builder".
   - Send from your own address: done when the mail domain is proven; note "Your domain is proven" or "Still sent from the address of the CMS".
   - Take a first order: done at the first order; note "N so far".
   For a store being set up every row shows a grey "Opens soon" pill (its address answers in a few minutes, with its certificate), notes say "Not started", "Copied from <store>. Look it over and it is done." (shipping, tax, mail when copied) or "Waits for the import in Mishka Migration." (products, first order, when imported).
5. Card "Sales, day by day" (open or paused store): one bar per day for 30 days, the best day in the strongest colour and today lighter, a sentence with the 30-day total and the best day, the average a day on the right, a tooltip with the date and the amount.
6. Card "What it uses": five rows (Products with "N on sale, N drafts", People of the team, Storage in GB, Emails in 30 days, API calls in 30 days). On Mishka Cloud each row has a bar against the plan limit and "of <limit>"; on an own server it says "no limit". A warning box lists the meters at the limit and close to it, says "At a limit the next one is refused; nothing is taken away." and has "See the plans" (#63). Each row opens the page the number comes from.
7. Danger card "Pause, close or move" (store open or paused) with three rows: Pause the store (or "The store is paused" with Open again), Move it to Mishka Cloud (own server) or Take it to your own server (Mishka Cloud), Close the store. For a store being set up the card is "Remove the store" with one row.
8. Right column, Mishka Cloud: a dark plan card with the price pill, the plan name and note, rows "Fee on payments" (percent and the fee of 30 days), "<Month> so far", "Bill of <day>, forecast", "Next plan" when chosen, and a button to #63 ("See the Hosted store plan" on Free, else "Plan, usage and bills").
9. Right column, own server: card "On your own server" with the installed and newest version of Mishka CMS, Mishka Commerce, Mishka Pay and Mishka Installer, a pill "Up to date" or "N updates", and "Versions and usage" (#63).
10. Card "People": one row per role of the store with an avatar per person (up to six) and the count, a line on roles, the button "Users of the CMS".
11. Card "Plugins that are on": a chip per plugin on in this store (tooltip: what it adds), "N of the M installed are on in <store>. Off here: ...", a link "Modules" (#58), or "No plugin is on in this store."
12. Card "Languages and address": Address, Import from (being set up from an import), Languages, Text runs (left to right or right to left), Currency, Time zone and Legal name (or "Not set"), or Sells (being set up); a link "Languages" (#39); the plugin point `commerce:store:cards`.

## Tabs and filters
None. The page shows one store, picked by the `:id` of the route. A master in All stores keeps All stores; the links to set-up pages carry this store.

## Forms
- No form of its own. Changes of the store's settings are made on Settings (#55), opened for this store.
- Export (#3): the shared form, export only, one file for "this store", columns Setting, Value, Setup step, Done, Usage, Limit. Toast: "store-<id>-<date>.<format> is ready: <store>, N columns." The ERP choice without a connector says the connector is a plugin.

## Actions
- Copy the address: toast "The address is copied."
- Settings: opens #55 for this store. Open the admin as this store: sets the store switch to it and opens #23.
- Pause: confirm "Pause <store>?" with "Visitors still see the products, and the buy button says "Back soon"." and the count of open orders that go on. Toast "<Store> is paused. Nobody can buy until you open it again." with Undo.
- Open again (banner or danger row): no confirm. Toast "<Store> is open again. The buy button is back." with Undo.
- Move to Mishka Cloud (own server): confirm; the store is copied with products, orders, buyers, settings and shop pages and stays open here until the copy is confirmed. Toast "The move of <store> is being prepared. Nothing changes for buyers until you confirm the copy."
- Take it to your own server (Mishka Cloud): confirm; a background export of products, orders, buyers, settings and shop pages. Toast: the export runs in the background and the notification centre tells when the file is ready.
- Close the store: confirm with a reason field that must equal the store name. The text says the shop pages are taken down, every open cart is emptied, orders, invoices and buyers stay, and lists the paid orders that still wait to be sent (up to three numbers and "and N more") with "Send or refund them first." On confirm a link is mailed to the owner's address and the store stays open until it is pressed. No Undo.
- Remove this store (being set up only): confirm "It was never opened, so nothing is lost. Its address is free again." Toast "<Store> is removed." with Undo and a link to Stores.
- Users of the CMS: opens the users page of the CMS with the people of this store.
- Every action needs a master. Pause, open, move, close and remove need `admin:dashboard:commerce:store`.

## States
- Loading: skeleton for the head card, tiles, chart and cards.
- Locked (a store admin): a lock card "This page is for the owner of the install", the text "A master user of the CMS opens every store here, with its plan, its usage and the buttons to pause or close it. You are signed in as an admin of <own store>: what you can change is in Settings.", buttons "Settings of <own store>" and "Back to the overview".
- Not found: "This store was not found", "It may have been removed while it was still being set up.", button "See all stores".
- State pills: Open (green), Paused (amber), Being set up (blue).
- Usage tones: a bar amber from 80% of its limit, rose at the limit.
- Being set up: no stats, no chart, no usage card, no plan rows with money ("Nothing until it opens").
- Error: a card that fails shows its own error line with Retry.

## Live
- `commerce:<store>:orders`: Today, Last 30 days, Orders in all, waiting to ship, today's bar, the "Take a first order" step.
- `commerce:<store>:stock`: Products on sale and the "Add a product" step.
- `commerce:<store>:payments`: the provider step and the fee of 30 days.
- `commerce:<store>:plugins`: the plugin chips.
- Open: no topic of #3 carries a store being paused, opened, made ready or removed; this page needs one (proposed `commerce:<store>:store`).

## Rules
1. Only a master opens the page; a store admin gets the locked state and no data of other stores.
2. A paused store takes no new order: the buy button says "Back soon", the shop stays visible, orders already placed go on. Pause is the same switch as on Settings (#55).
3. Close is never immediate: it needs the store name typed and a press on the link mailed to the owner of the install. Orders, invoices and buyers are kept; shop pages are taken down and open carts emptied.
4. Close warns about every paid order not yet sent (to ship, on hold, packed).
5. Only a store that was never opened can be removed, and the removal can be undone.
6. Set-up steps are read from the pages that hold them, never stored: a step is done when its own data says so.
7. A store being set up has no money, no usage and costs nothing until it opens.
8. On an own server nothing has a limit; on Mishka Cloud a limit refuses the next one and never takes away what exists.
9. Money of the store is shown in its own currency; the plan price and the bill are in USD.

## Data
- Reads: the CMS site (host, languages through `MishkaCmsCore.Runtime.Languages.site/1`), `StoreProfile` (paused, time zone, legal name, text direction, currency), `Product`, `ShippingZone`, `ShippingRate`, `Order`, `Customer`, provider accounts from `mishka_pay`, the mail domain state of the CMS mailer, people of the store from `UserPermission`, plugins per store from mishka_installer, the plan and bill from the limits module of #16.
- Writes: `StoreProfile` (paused), the CMS site (remove a store being set up), an export file by a job, the close link by `MishkaCmsCore.Mail`.
- Aggregates: one grouped read gives today, 30 days, orders in all, to ship, buyers and products on sale (the same aggregate as the row of #61); one grouped read by day for the chart; one count read for zones, rates and providers (the set-up steps).

## How to build it
- Shape: detail template of Commerce made of gervaz parts (#3). No gervaz form; Settings (#55) holds the edits. Waits for the read mode of #19 if the info card is drawn from a form.
- `on_mount MishkaCmsCore.Accounts.AdminSite`; the page refuses a non-master before any read.
- Each card loads with its own `assign_async`: head and stats, set-up steps, chart, usage, people, plugins. About six queries a load, none per row.
- Close and the moves run as Oban jobs; the export tells the owner with `MishkaCmsCore.Notify.deliver/2` and a download link; each change is an Activity entry of the CMS.
- Installer events: `commerce:store:cards` (a plugin gets the store and the reader, returns cards to add). Following the naming rule: `commerce:store:before_pause` and `commerce:store:before_close` (a plugin may refuse with a reason), `commerce:store:paused`, `commerce:store:opened`, `commerce:store:closed` (notices).
- Automation: the three notices are trigger events (`automation:trigger_events`).
- Tests: master only, store admin locked, not found; each set-up step from its data; pause blocks a checkout and keeps placed orders; open again; close needs the exact name and the mailed link; close lists waiting paid orders; remove only for a store never opened, with Undo; usage bars at 80% and at the limit; self-hosted shows no limit; live order moves the tiles.

## Depends on
- #16; #6 for providers and the fee; #9 for orders; #5 for products; #10 for zones and rates; #14 for emails and settings.
- Pages: #61, #63, #55, #23, #29, #42, #35, #37, #38, #54, #26, #39, #58, #60.
- Needs: #19 (read mode), #20 (core).

## Decisions taken in the design
- Seven set-up steps, in a fixed order, each opening its own page.
- Pause keeps the shop visible with "Back soon" on the buy button.
- Close asks for the store name and a mailed link to the owner, and lists the paid orders still waiting.
- Remove exists only for a store being set up, with Undo.
- Move between Mishka Cloud and an own server sits here, as one flow that keeps the shop open until the copy is confirmed.
- Open: the shape (#3) says "Edit in a drawer", but the page has no edit form; edits go to Settings (#55).
- Open: "Check the tax" and "Put the shop on a page" are always shown as done; what makes them not done is not decided.
- Open: people are counted by role (Owner, Shop manager, Packer, Support); the CMS gives permissions through `UserPermission` and has no role resource.
- Open: the name of the limits module and where the Mishka Cloud bill is read from.

## Done when
- [ ] A master opens a store from Stores and sees the head card, tiles, steps, chart, usage, people, plugins and info.
- [ ] A store admin sees only the locked card.
- [ ] Each set-up step shows the right state and opens its page for this store.
- [ ] Pause stops buying, keeps the shop visible, and Open again brings the buy button back; Settings shows the same.
- [ ] Close cannot run without the exact name and the mailed link, and warns about waiting paid orders.
- [ ] A store being set up shows "Opens soon", no numbers, and can be removed with Undo.
- [ ] Usage rows show limits on Mishka Cloud and "no limit" on an own server.
- [ ] A new order moves Today and the chart without a reload.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
