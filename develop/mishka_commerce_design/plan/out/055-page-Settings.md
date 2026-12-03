Page: Settings: the rules of one store as plain switches
---
Part of #14, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner or a shop manager opens one page to see and change what belongs to the store itself: the legal details printed on papers, the order numbers, the rules Commerce follows by itself (orders, stock, buyers) and three numbers that tune them. The same page shows where every other part of the store stands, the plan, who can do what, the last changes and the buttons to pause or close the store. It replaces the long "general settings" pages of the shop platforms people know with a few cards of plain switches.

## Where it sits
- Menu: "Settings" in the Commerce group (#3). Under it: Stores (#61, master only) and Plan and usage (#63).
- Route: `/admin/dashboard/commerce/settings`.
- Breadcrumb: "Commerce" (#23), then "Settings".
- Opens from it: "All stores" opens #61 (master only); "Open Payments" opens #35; each tile of "Set up elsewhere" opens its page (#42, #35, #37, #53, #38, #39, #54, #51, #28, #57, #58, #60); the plan button opens #63; "Users of the CMS" and "Open the role in the CMS" open the users and roles of the CMS; "Activity" and "Open the Activity" open the Activity of the CMS filtered to Commerce and this store.
- Opens it: the menu; the risk hold banner of #27; the shared cards of #61 and #62 ("People", "What happened", "Settings"); #63; #57; the phone pages #68 and #69.
- Permission: `admin:dashboard:commerce:settings`. The plan button and Close need a master.

## What it holds
1. Store pick (`<storepick/>` of #3) for a master in All stores. The store picked is kept on every settings page.
2. Paused banner, only while the store is paused: "<Store> is paused: nobody can buy", the line "Visitors can look at the products. The buy button says "Back soon". Orders already placed go on as usual." and "Open again".
3. Card of the store (left column): icon tile, store name, its address and what it sells, button "Change". Two columns: Legal name, Address, Phone; Currency (code and name), Main language (from #39), Time zone, Weights. A line: the legal name and the address are printed on invoices, packing slips and the footer of emails; the currency cannot change after the first order.
4. Card "Order numbers" with "Change": three tiles, Prefix ("before every number"), Next order (prefix and number, "the last one was ..."), Invoice ("INV-" prefix and the same number, "same number as the order").
5. Card "Rules of the store" with a segmented control Orders, Stock, Buyers, and the switches of that group (each with its title and a note, the list is in "Forms"). Under Orders a note on test mode: "an order paid with the test keys of the provider is a test order. It is in no list and in no number, only under the view "Test orders" on Orders. The keys are on Payments." with "Open Payments". Under Buyers the privacy line: in the last 30 days N buyers got a file with their data and N people were erased on request, each request is in Activity (or "No buyer asked for their data or to be erased in the last 30 days."), with "Open the Activity". Then three number tiles, each opens its form: "Unpaid order is cancelled after" N days (bank transfer and pay-at-a-store), "Stock is held for" N minutes (while the buyer is at the checkout), "Stock is low under" N pieces (one product can set its own line).
6. Card "Set up elsewhere": twelve tiles, each with a short state line and a pill, opening its page:
   | Tile | Line | Pill |
   | --- | --- | --- |
   | Shipping | N zones, N rates | Ready, or Empty without a zone |
   | Payments | provider names, or "No provider is on" | Ready, or Off |
   | Tax | "Prices include tax" or "Tax is added at the checkout" | Ready |
   | Payouts | "To the bank of <store>" | Ready, or Sent back when the bank returned a payout |
   | Storefront | Shop pages and blocks | Ready |
   | Languages | the languages | Ready |
   | Emails | In N languages | Ready, or Check DMARC |
   | Discounts | Codes and automatic offers | Ready |
   | Order flow | N steps, N workflows | Ready |
   | Rules | N of M on, N wait for Mishka Automation | Ready |
   | Plugins | N plugins on, N updates waiting | Ready, or Update (master) |
   | Developers | API keys and webhooks | Ready |
   Under the tiles the plugin point `commerce:settings:sections` (a plugin's own settings section, shown with the others).
7. Plan card (right column, dark). On Mishka Cloud: "Plan on Mishka Cloud", a price pill (monthly price or Free), the plan name and note, rows Fee on payments (percent and the fee of 30 days), Products drafts included (used of limit, or "no limit", with the on-sale note), "<Month> so far", "Bill of <day>, forecast", Next plan when one is chosen; a meter of products against the limit with "N more products can be added on this plan." or "The limit is reached. A new product needs the Hosted store plan."; button "See the Hosted store plan" (Free) or "Billing and invoices". Self-hosted: "Self-hosted", pill "Open source", "Your own server", a note that nothing is paid to Mishka for a sale, rows Commerce (version), Updates (with the CMS), Fee on payments (none, only the provider); button "Move this store to Mishka Cloud".
8. Card "Who can do what" with "Users of the CMS": one row per role (Owner, Shop manager, Packer, Support) with its short scope and the number of people ("1 person", "N people", "nobody"). A row opens a drawer: chips (people, "Role of the CMS"), a "Can" list, a note that a role is changed in the CMS where Commerce lists its permissions next to Blog and Documents, button "Open the role in the CMS". Refund limits shown in the roles: Shop manager up to three times the average order, Support up to one average order.
9. Card "Last changes": up to six entries from the Activity of the CMS for this store (what, then who, the page and when), newest first; "Open the Activity".
10. Card "Pause or close" (red border): Pause the store ("For a holiday or a stock count. The shop stays visible.") or "The store is paused" with Open again; Close the store ("The shop pages go away. Orders, invoices and buyers are kept, as the law asks."), locked with a padlock for a store admin.

Header actions: Import / Export, "All stores" (master), "Activity". The header line: "Everything here is of <store> only. Another store of this install has its own settings."

## Tabs and filters
No list, so no filter. The segmented control of block 5 picks the switch group (Orders is first). The store pick of a master is the only other choice.

## Forms
All four are standard gervaz forms in a drawer; the switches change at once.

**Details of the store** (submit "Save"). Sub: printed on invoices, packing slips and emails of the store.
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Legal name | text | yes | Up to 80 characters. |
| Address | text area | yes | Up to 200 characters. |
| Phone | text | no | Up to 24 characters. |
| Weights | select | no | Grams and kilograms; Ounces and pounds. |
| Time zone | select | no | The store's zone and a list of zones. Help: "Reports, "today" and the cut-off for same-day sending use this time." |
Save trims the texts and writes them. Toast "The details of <store> are saved." with Undo.

**Order numbers** (submit "Save"). Sub: the next order gets the new prefix, older orders keep their number.
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Prefix | text | yes | Up to 4 characters; two to four letters or digits: "Use two to four letters or digits, with no space." Saved in capitals. |
| (none) | info | | "The number itself cannot be set back: <next> is next. A gap in the numbers is not allowed on invoices in most countries." |
Toast "The next order is <PREFIX>-<n>." with Undo.

**One number** (three forms of the same shape, submit "Save"): one whole-number field with its unit and the help "A whole number from <min> to <max>."
| Form | Unit | Min to max | Default | Sub |
| --- | --- | --- | --- | --- |
| Cancel an unpaid order after | days | 1 to 14 | 3 | The buyer gets one reminder a day before. |
| Hold stock for | minutes | 5 to 60 | 15 | Too short and a buyer loses the item while typing the card; too long and others see "Sold out". |
| Stock is low under | pieces | 1 to 50 | 5 | Used for the warning to the team and for "Only a few left" in the shop. |
The same value gives "<title> stays at N <unit>." and writes nothing; else "<title>: N <unit> now." with Undo.

**Switches of "Rules of the store"** (each with its note; toast "<title>: on now." or ": off now." with Undo):
| Group | Switch | Default |
| --- | --- | --- |
| Orders | Take the money when the order is placed (off: the card is only held and charged when the parcel is sent) | on |
| Orders | Hold orders the payment provider marks as high risk (held orders are not packed until someone looked) | on |
| Orders | Cancel an order that is not paid (after the days above; the stock goes back) | on |
| Orders | Archive an order 30 days after delivery (stays in search and reports) | on |
| Orders | Make an invoice for every paid order (a PDF with the legal name, sent with the confirmation) | per store |
| Stock | Hold stock while the buyer pays (the minutes above) | on |
| Stock | Sell what is not on the shelf (one product can still allow it) | off |
| Stock | Hide a product that is sold out (off shows "Sold out" and "Tell me") | off |
| Stock | Warn the team when stock runs low (through the notification centre) | on |
| Buyers | Ask before sending marketing email (an unticked box; answer and date kept) | on |
| Buyers | Erase a buyer on request after 30 days (orders kept without the name) | on |
| Buyers | One account for the site and the shop (buyers are users of the CMS site) | on |
| Buyers | Only buyers can review a product (needs the plugin Product reviews) | per store |

## Actions
- Open again (banner or card): no confirm. Toast "<Store> is open again. The buy button is back." with Undo.
- Pause: confirm "Pause <store>?" with "Visitors still see the products, and the buy button says "Back soon"." and "N open orders go on as usual." (or "No order is open now."). Toast "<Store> is paused. Nobody can buy until you open it again." with Undo.
- Close (master only): confirm "Close <store>?": the shop pages are taken down and every open cart emptied; orders, invoices and buyers stay; the store name must be typed. Then "Closing asks the owner of the store to confirm by email first. Nothing has changed yet." Nothing changes before the mailed link is pressed (#62). A store admin gets "Only the owner of this install, a master user of the CMS, can do this. Ask them if it is needed."
- Plan button (master only): a toast with "Open Plan and usage" (#63). A store admin sees it locked with "Only the owner of this install changes the plan or moves the store."
- Import / Export: the shared form of #3, columns Section, Setting, Value, rows found by Setting (a settings file of another store sets this one the same way, with a dry run first); file `settings-<store>-<date>`.
- Every change needs `admin:dashboard:commerce:settings`; plan and close need a master.

## States
- Loading: skeleton cards. Paused: the banner and the row "The store is paused".
- Store admin: plan button and Close pale with a padlock and the line that says who can. All stores: the master picks one store; nothing here sums stores.
- Pills of block 6: Ready (green), Empty and Check DMARC and Update (amber), Off and Sent back (red).
- Error: a save refused shows its reason in the form; nothing is written.

## Live
- `commerce:<store>:store`: paused or opened moves the banner and the pause row; a plan limit near moves the meter.
- `commerce:<store>:plugins`: the Plugins tile, the Rules tile (Automation on or off) and the plugin sections.
- `commerce:<store>:payments`: the Payments and Payouts tiles and the fee of 30 days. `commerce:<store>:orders`: the next order number and the open orders named in the pause confirm.

## Rules
1. Every value on this page belongs to one store; another store of the install has its own.
2. The currency cannot change after the store's first order.
3. Order numbers run with no gap; the number cannot be set back; a new prefix applies from the next order; the invoice uses the order number with "INV-".
4. The prefix is two to four letters or digits, saved in capitals.
5. Unpaid days 1 to 14, hold minutes 5 to 60, low line 1 to 50, whole numbers only.
6. A paused store takes no new order; the shop stays visible; placed orders go on.
7. Close needs a master, the typed store name and the mailed confirmation; orders, invoices and buyers are kept.
8. A switch here and the same switch on #57 are one value.
9. Test orders count in no list and no number, only in the "Test orders" view of #26.

## Data
- Reads: `StoreProfile` (legal name, address, phone, weights, time zone, prefix, paused), the plain switches and numbers through `MishkaCmsCore.Settings.get/3`, `Order` (last number, open orders), `ShippingZone`, `ShippingRate`, `FlowStep`, `Rule`, `PrivacyRequest` (30 days), provider accounts from `mishka_pay`, plugins per store from mishka_installer, people per role from `UserPermission`, the Activity of the CMS, the plan from the limits module of #16.
- Writes: `StoreProfile`, settings through `Settings.put_as/4`.
- Aggregates: one count read for zones, rates, providers, languages, flow steps, rules on and plugins on, the same numbers #42, #35, #39, #28, #57 and #58 show; privacy requests of 30 days; the bill of the month from #63.

## How to build it
- Shape (#3: tabs form of switches): a custom template of Commerce made of gervaz parts, with four standard forms in a drawer; see "Decisions".
- Plain switches and numbers are `Settings.define/3` entries with `scope: :site`, registered on `settings:register`; the store details are `StoreProfile`. A table-less resource records every settings act in the event log, so it shows in Activity.
- `on_mount MishkaCmsCore.Accounts.AdminSite`; each card loads with `assign_async`; about six queries a load, none per tile.
- Plugin point `commerce:settings:sections`: a plugin gets `%{site_id, actor}` and returns its sections (title, fields from its settings struct, a link).
- Pause and close go through `commerce:store:before_pause` and `commerce:store:before_close` (a plugin may refuse with a reason), then `commerce:store:paused`, `commerce:store:opened`, `commerce:store:closed` (as in #62). Close is an Oban job after the mailed link.
- Tests: each form's limits and errors, prefix in capitals and next number, same value writes nothing, every switch with Undo, a switch agrees with #57, pause blocks a checkout and keeps placed orders, close only for a master and only after the link, store admin locks, tile counts equal their pages, plugin section shows only when the plugin is on.

## Depends on
- #14; #16 for the plan and the limits module; #6 for providers.
- Pages: #23, #26, #27, #28, #35, #37, #38, #39, #42, #51, #53, #54, #57, #58, #60, #61, #62, #63.
- Needs: #20 (core) for the Activity filter by store.

## Decisions taken in the design
- Order numbers have no gap and invoices take the same number.
- Risk hold is a store switch, on by default; #27 links here.
- Test orders are kept out of every list and number.
- Pause is open to the store admin; close and the plan only to a master.
- Open: #3 names the shape "Tabs form of switches"; the page is a set of cards with drawer forms.
- Settings import and export like every page: a file sets a store up the way another one is.
- Open: roles Owner, Shop manager, Packer and Support with refund limits are drawn, but the CMS gives permissions through `UserPermission` and has no role resource or refund limit.
- Open: #62 asks a master for pause; this page lets a store admin pause.

## Done when
- [ ] Details, order numbers and the three numbers save with their limits and toasts, with Undo.
- [ ] The next order and its invoice use the new prefix; older orders keep theirs.
- [ ] Every switch changes at once, has Undo and agrees with #57.
- [ ] The tiles of "Set up elsewhere" show the same counts as their pages and open them.
- [ ] Pause stops buying and Open again brings the buy button back.
- [ ] A store admin cannot close the store or change the plan; a master closes only after the mailed link.
- [ ] A master in All stores picks a store and every value is that store's.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
