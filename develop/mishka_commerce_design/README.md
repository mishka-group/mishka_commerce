# Mishka Commerce: admin design

The source of the design canvas "Mishka Commerce admin". Each board is a `.page` file that the kit builds into one canvas file.

## Folders

- `kit2/` the kit: `pages/*.page` (one per board), `data.js` (the one sample world), `runtime.js` and `shell.html` (the admin chrome), `build.py`, `layout.py`, `site.py`, `test.mjs`. `export-samples.mjs` writes the sample world as the JSON files Commerce's seeds and test kit read (`lib/mishka_commerce/dev/data/`): run it after the data changed.
- `project2/` built canvas files (`<Name>.dc.html`, `canvas.json`). Made by the build, not edited by hand.
- `preview/` and `site/` local copies to open in a browser. Made by the build.

## Build

```bash
cd kit2
python3 layout.py map      # writes pages/Map.page
python3 build.py           # builds every page into ../project2 and ../preview
python3 layout.py canvas   # writes ../project2/canvas.json
python3 site.py            # builds ../site, open site/index.html
```

## Check

```bash
node test.mjs static            # rules on the built files
node test.mjs smoke             # presses every control of every page
node test.mjs shot Order out.png --store '{"sel":{"order":"kiln10467"},"mode":"cloud","slots":"on"}'
node world.mjs "sim.toShip"     # ask the sample world a question
node hubtest.mjs                # walks the boards the way a downloaded copy does
node check.mjs [Board ...]      # deep checks: every store and mode, wording, money, frames, forms, Cancel, Undo, shared numbers
python3 layout.py fit           # sets each frame from the tallest real height the checks saw
```

`kit2/GUIDE.md` is the contract for writing a board: the order of work for a step (data first, boards in parallel by up to three writers, links last), the rules `check.mjs` enforces and the ones a person checks. A click-through looks for new kinds of problems; each kind it finds becomes a rule in `check.mjs`.

## What is special here

- **Three stores, one install.** `data.js` holds Kiln & Co. (USD), a tea store (JPY, tax in the prices) and a coffee roaster (AED, right to left). The store switch changes every number.
- **Design bar.** The dark bar on top of each board is not part of the admin. It switches hosting (self-hosted or Mishka Cloud), the role (master or store admin) and the plugin slot outlines. The values live in the shared store as `mode`, `role`, `slots`.
- **Plugin slots.** `<slot n="commerce:order:side">…</slot>` wraps what a plugin added, `<slot0 n="…" what="a card"/>` marks an empty slot, `<plug n="Parcel labels"/>` is the "added by a plugin" chip. A slot name is the mishka_installer event a plugin answers.
- **One download.** The download of a board carries the board and what it imports. `build.py` (`hub_via`, `hub_wrap`) makes the Map import the Overview and the Overview import every other board, so the zip of the Overview (or the Map) holds every board. In a downloaded copy a link shows the board in place; inside the canvas nothing changes.
- **Steps.** A row of `LAYOUT` in `layout.py` is one step of the plan, so a new board never moves an old one. The menu in `build.py` (`MENU`) carries the step of each page; a page that is not drawn yet shows its step and a toast.

## Plan

41 boards in six steps, all drawn: step 1 (Map, Overview, Orders, One order), step 2 (products and stock), step 3 (fulfilment, returns, carts, customers, discounts), step 4 (shipping, payments, tax, payouts, storefront, languages, emails, settings), step 5 (Extend: modules, one module, order flow, rules, custom fields, developers, segments), step 6 (stores, one store, plan and usage, on a phone).

## Step 2 and the Overview dashboard (2026-12-02)

- **Data modules.** `kit2/data/catalog.js` (products, variants, collections, batches, stock moves) and `kit2/data/dash.js` (`D.dash(sim, range)`: visits, funnel, channels, money, payments, places, hours, buyers, codes, searches) are pasted into `data.js` at build time.
- **Shared store keys.** `stk` {sku: change}, `moves` [], `reorder` {sku: low from}, `prod` {id: change}, `newProds` [], `imported` {store}, `col` {id: change}, `newCols` [], `menuOrder` {store: [ids]}, `recv` {batch: true}, `batches` {store: []}, `rev` {"prod:i"}, `plog` [], `lowMail`, `autoDraft`, `goal` {store: n}, `dashHide` {card: true}.
- **Stock rule.** "To sell" is the sample number plus hand changes minus units held by open orders. "On the shelf" is to sell plus held.
- **Slots added.** `commerce:products:filters`, `commerce:products:columns`, `commerce:product:actions|main|timeline|side`, `commerce:product_edit:sections|kinds`, `commerce:collections:rules`, `commerce:collection:side`, `commerce:stock:filters|locations`, `commerce:overview:needs|cards|channels`.
- **Overview.** Page state: `drange` (7, 30, 90, 365), `dmetric` (sales, orders, avg, visits, conv), `dcmp`, `lens` (all, sell, ship, money). The line of the chart is an SVG path, its fill a clipped gradient, the hover is CSS only.

## Step 3 and the owner's notes (2026-12-02)

- **Boards.** Fulfilment, Shipment, Returns, Return, Carts, Cart, Customers, Customer, Discounts, Discount. Selection keys: `shipment` (an order id), `ret`, `cart`, `customer`, `discount`.
- **Data module.** `kit2/data/ops.js`: customers, discounts, carts, shipments, returns, and the order flow (`D.flow(store)`, `D.flowDrawer`, `D.retDo`, `D.retSet`). `D.usdOf(sim, cur)` is 1 inside one store (amounts are in the currency of the store) and the USD rate in All stores.
- **Order steps are open.** `D.FLOW_CORE` plus the steps plugins add (Kiln has "Picked" from a Warehouse plugin). Each step lists the Mishka Automation workflows that start on it. Slot `commerce:order:steps`. The Order flow page of step 5 edits it.
- **Import and export on every page.** `<io/>` ("Import / Export") and `<io1/>` ("Export") in `@@actions`, with `io: D.io(H, {what, file, all, shown, picked, cols, match, one, noImport})` in the page values (`kit2/data/io.js`). Formats include an ERP connector (SAP and others) as a plugin. Runs are written to the CMS Activity and reported in the notification centre.
- **Overview, Customize.** As the CMS dashboard: drag and drop, Move earlier or later, three widths, hide, Card library, Reset, Done. Kept in the shared store as `dash` {order, span} and `dashHide`. "Needs you" shows four lines and "Read more".
- **Side menu.** Its foot (status, Settings) sits at screen height on every board (`shell.html`, sticky inner box).
- **Shared store keys added.** `cust`, `newCust`, `disc`, `newDiscs`, `discStack`, `cart` {id: {mailed, won, gone, offer}}, `cartRules`, `shipRules`, `ship` {id: {asked, claim}}, `rt` {id: state}, `rtMeta`, `retRules`, `ord[id].picked`.
- **Slots added.** `commerce:customers:groups`, `commerce:customer:actions|side|timeline`, `commerce:discounts:kinds`, `commerce:discount:actions|side`, `commerce:carts:recovery`, `commerce:cart:actions|side`, `commerce:order:steps`, `commerce:fulfilment:carriers`, `commerce:shipment:actions|side`, `commerce:returns:reasons`, `commerce:return:actions|side`. The Map reads all slots from the pages (`read_slots` in `layout.py`).
- **Rules for the feature plan (owner).** Use what the CMS has to the maximum: the log is the CMS Activity, notices go to the CMS notification centre, the Overview follows the CMS dashboard. Enterprise links (SAP, DSD and the like) are separate plugin modules. Warehouse management and more order steps come as plugins on the order flow.

## Step 4: how the store is set up (2026-12-02)

- **Boards.** Shipping, Zone, Providers (menu: Payments), Provider, Tax, Payouts, Kit (menu: Storefront), Languages, Emails, Settings. Selection keys: `zone`, `provider`.
- **Data module.** `kit2/data/setup.js`: countries, zones and rates, boxes, providers and ways to pay, tax registrations, payouts, storefront blocks and shop pages, shown currencies, language progress, emails, store details.
- **Settings are of one store.** `D.setStore(H)` gives the store a settings board works on (`sid`, `m(n)` for native money, `get(k, d)`, `put(patch, text, tone)`). In All stores a master picks the store with `<storepick/>` (page value `sp`), page state `sst`.
- **Shared store keys.** `cfg` {store: {key: value}} for every switch and number (`D.cfg`, `D.cfgPut`, `D.togs` with the `<togs x="list"/>` macro), `zone`, `rate`, `newRates`, `newZones`, `prov` {store:id: {on, test}}, `meth`, `methOrder`.
- **Undo.** `H.put` merges one level, so an undo that must remove an entry uses `H.swap(patch)`, which replaces the keys whole.
- **Reused from the CMS.** Shop pages are CMS pages made by the installer and changed in the page builder, team notices go to the notification centre, roles and people are those of the CMS, the change log is the Activity, the mailer is the one of the CMS, each email is a workflow when Mishka Automation is installed.
- **Slots added.** `commerce:shipping:rates|carriers`, `commerce:zone:side`, `commerce:payments:providers`, `commerce:provider:methods|side`, `commerce:tax:services`, `commerce:payouts:exports`, `commerce:storefront:blocks`, `commerce:languages:markets`, `commerce:emails:channels`, `commerce:settings:sections`.
- **Side menu.** The inner box is as tall as the screen (828px in a 900px view) and the list scrolls inside it (`data-mk-navlist`), so the status box and Settings stay on the first screen. The current entry is scrolled into view.

## Faster and safer steps (2026-12-02)

- **`check.mjs`.** Loads every board in eight store and mode mixes (kiln, matcha, dar, All stores, Cloud, store admin, slots shown, Free plan on Cloud). It fails on: an error or an empty hole, wording a person would not write (plural after 1, double period, a dash, design wording, an unresolved value), money of another store, another store named inside one store, anything that sticks out or is cut off, a frame shorter than the page. Then it presses every control (two of a kind) and one level into panels: Cancel must change nothing, Undo must give back exactly the saved data, every form is audited (text has `len`, a number has `min` and `max`) and sent once. Last, shared numbers must agree across boards.
- **Shared numbers.** A page returns `facts: {key: n}` for every count another board also shows. `D.setupSum(S, sid)` and `D.langsNow(S, sid)` are the one count for zones, rates, ways to pay, providers and languages.
- **Undo helpers.** `H.act(patch, text, opts)` for a change with one write, `var was = H.now()` then `undo: H.back(was)` for a change with several. The stock ledger (`moves`) is the one place where an undo adds a line.
- **Test markers in the shell.** `data-mk="undo|cf-go|cf-cancel|fm-submit|fm-next"`, `data-mk-facts`, and `data-anycur="1"` on a place that shows other currencies on purpose.

## Steps 5 and 6: Extend and the install (2026-12-02)

- **How they were made.** Data first by the lead (`kit2/data/extend.js`, `kit2/data/stores.js`), a brief for the writers (`kit2/BRIEF-steps-5-6.md`), then four writers in parallel, each with their own pages, build tag and data file (`data/dev.js`, `data/custom.js`, `data/phone.js`), then links, Map and checks by the lead.
- **Plugins.** `D.PLUGS` (7 installed, 9 in the library, SAP and direct store delivery as enterprise modules), `D.plugsNow(S)`, `D.plugOn(S, sid, id)`, `D.plugSum(S, sid)`, `D.plugBusy(S, sid, id, orders)` (why a plugin cannot be switched off right now). Keys: `plug`, `plugAdd`, `plugGone`, `plugVer`. Older boards follow the switch: stars (Products, Product, the review email, the Stars block) with Product reviews, gift notes (Orders, Order, the block) with Gift notes.
- **Slots and events.** `build.py` (`slot_list_js`) reads every slot from the pages into `D.SLOTLIST`, so `D.slotsNow(S, sid)` on Extend never goes stale. `D.EVENTS_IN` are the server events of mishka_installer, `D.EVENTS_OUT` the events of webhooks and of the "when" of a rule.
- **Order flow.** `D.flowNow(S, sid, orders)` is the flow with renamed steps, steps of the store, who does each one, targets and workflows; the counts are the lanes of Fulfilment. Keys: `flowName`, `flowAdd`, `flowWho`, `flowHrs`, `flowOff`. The board of an order shows renamed and added steps.
- **Rules.** `D.builtRules(S, sid)` gathers the switches of other boards and writes to the same place (`cfg`, `shipRules`, `cartRules`, `retRules`); `D.rulesNow` are the custom when/if/then rules (`rule`, `newRules`).
- **Segments.** `D.segsNow(sim, S)` counts each segment from the buyers of the Customers board (`seg`, `newSegs`).
- **Stores and plan.** `D.storesNow(sim, S)`, `D.setupSteps`, `D.useNow` (meters against `D.PLAN_CAP`), `D.billNow`, `D.billsPast`, `D.TEAM` (Settings counts people from it). A store made with the wizard lives in `newStores`. Plan prices, limits and the fee are sample values the owner has not confirmed.
- **Languages.** The Languages board shows two kinds of text: texts of the store (translated in the admin) and fixed texts from the Gettext catalog of the site (`D.FIXED`, `D.fixedTexts`), compiled with the release and read-only there.
- **Kit changes of this round.** Undo takes back only its own change (`undoOf` in `runtime.js`; `H.act`, `H.back`), forms keep the cursor when an error goes away, a number field takes `step`, limits are written with their unit. `check.mjs` starts every press from a fresh board (`__mk.fresh` in `mini.js`) and proves that Undo of an older message leaves a newer change alone. `data/setup.js` was split into `setup.js`, `ship.js` and `pay.js`.
- **Custom fields.** `D.cfieldsNow(S, sid)` in `data/custom.js` (keys `fld`, `fldOrder`, `newFlds`); `D.cfieldVal(f, product, variant)` gives the value on a real product. The product editor shows the product fields of the store in a "Custom fields" section.
- **Developers.** API keys, webhooks and deliveries in `data/dev.js` (keys `devKeys`, `devKeyGone`, `devHooks`, `devHookOn`, `devHookGone`, `plugAsk` for a package asked for by Hex or Git address). Sample prices of library plugins are `D.PLUG_PRICE` there.
- **Plan.** A move to another plan waits for the next bill in `planNext {store: plan}`. Emails, Plan and usage and One store read the count of sent emails from `D.mailsSent` (fact `mails30`).
- **On a phone.** `data/phone.js`; four phones drawn at 390 by 803, scale 0.64. Order actions write the same keys as Fulfilment.
- **Gated by a plugin switch.** WooCommerce import (Products) needs Mishka Migration on; the Rating rule (Collections) needs Product reviews; the Note column (Orders) needs Gift notes in a store of the view.
- **Canvas rows.** Step 5 at y 10470, step 6 at y 14560. The Map lays its slot list in four columns so it stays inside its frame (height 2480).
- **Known limit.** A store made with the wizard on Stores exists only on Stores and One store; the other boards know the three sample stores.

## Click-through and fixes (2026-12-02)

- **How.** Three testers pressed through all 41 boards as a shop owner, an agency owner and a store admin; three fix lanes plus the lead fixed what they found (each lane its own pages, data file, build tag and scratch folder).
- **A switched-off plugin leaves no trace.** `check.mjs` loads every board once more with Product reviews, Gift notes, Warehouse and Mishka Migration off (`plugsoff`) and fails on any visible part marked "Added by the plugin ...". `D.whOn(S, sid)` decides the step "Picked" and the lane "To pick" in every store (`D.lanes(orders, S)`, `D.flow(store, S)`).
- **One fee, one bill.** `D.byProv(sid)` is the share of sales that goes through a provider; the fee of 30 days (`feeMonth`) is taken on that share only and Payouts, Plan and usage, Settings and One store all read it. `D.billNow` gives `soFar` (this month up to today) and `forecast` (the next bill at the pace of 30 days); totals are sums of rounded lines; a store being set up is not billed (`starts`). Facts `billSoFar`, `billForecast`.
- **Limits.** A meter of `D.useNow` is `full` (at the limit, rose) or `near` (80% or more, amber); `D.useWord(use)` is the one wording for Stores, One store, Plan and usage, Settings and the Overview.
- **Plan change.** Done on Plan and usage in both directions (`planNext` may be `hosted` or `free`, shown on Settings, Stores and One store through `D.planNext`).
- **Slots.** `D.slotSum(S, sid)` counts slots by name and by place (a slot can be drawn on several boards); the Map says "N plugin slots, drawn in M places". `commerce:io:sources` is drawn on Products.
- **Needs you.** `D.needsNow(sim, S)` (`data/phone.js`) builds the phone list in the same order as the Overview; both declare the fact `needs`.
- **Custom fields preview.** Each tab opens on the record that has the most values.
- **`check.mjs` refuses unknown board names** (zsh does not split an unquoted variable: write the names one by one).
- **Left as it is.** Phones and boards stay left to right in the Arabic store; a paused store shows no notice on other boards.

## Live view, under Overview (2026-12-02)

The owner asked for one view that shows everything that moves in the shop as it happens, like the control rooms of the Automation and Cloud canvases. It is the board `Live` (menu Overview > Live view, file `kit2/pages/Live.page`, data `kit2/data/live.js`), board 42 of the design, placed right of the Overview on the canvas (Orders and One order moved right to make room).

- **Nothing is counted twice.** The stream is read from the same orders, stock, flow steps, providers and plugins as the other boards: `D.liveEvents(sim, S, T)` (the last `D.LIVE_WIN` seconds; with `{order: id}` the whole story of one order), `D.liveVis` (people on the shop, a sample that follows the visits of the store), `D.liveTrace` (one order against the steps of its store, with the time left to the target of the next step), `D.liveMinutes`, `D.liveStock`, `D.liveLook`, `D.liveStep`.
- **The live map** has five columns: where visitors come from, on the shop, paying (the providers that are on), the order steps (`D.flowNow`, so a plugin step such as "Picked" or a step a store added shows by itself), after the sale. A box pressed once follows only its lines and events (a step box also follows the orders that wait there), its "Open" link goes to its board. A line turns green for a few seconds when something just went through it.
- **A switched-off plugin leaves nothing**: its box, its step and its lines in the stream are read through `D.plugOn` / `D.whOn`.
- **CMS first**: older lines are in Activity of the CMS, "What rings the bell" is a personal choice (shared key `liveBell`) that goes to the notification centre of the CMS, emails are those of the CMS mailer.
- **Slots**: `commerce:live:boxes` (a box of its own on the map) and `commerce:live:events` (its own kind of event).
- Page state: `lvFocus`, `lvKind`, `lvQ`, `lvTrace` (also set by the hint `order` from another board), `lvMore`. Facts: `needs`, and in one store `lanePick`, `lanePack`, `lanePacked`, `laneWay`.
- Kit fix found on the way: `layout.py fit` grew every frame by 20 px on each run, because the check measures max(content, frame). It now moves a frame only when the content is taller. A new board starts with a small `height=` so the first load run measures its real content.
- **Click-through of the live view (Sonnet, 2026-12-02)** found ten things, all fixed: a refund or "Mark as paid" made on the Order board is now a line of the stream (every board already writes what it did to an order as `did: [{t, n, at, plug}]`; `data/live.js` reads it, so any future action shows by itself) and a refunded order says so on its card; "on the shop now", open carts and "at the checkout" come from one function, `D.shopNow` in `data/dash.js`, read by the Overview and the live view; Pause is kept in the shared store (`frozen`), so every board stands still together and nothing jumps back on Resume; a step of the store's own has no plugin mark; in All stores a line wraps to two lines with its store under it; the live view keeps ticking for a quarter of an hour without a touch (other boards stop after 45 seconds to keep the canvas light); an export of zero rows says so (`D.io`, every board); the refund form of an order that was paid by hand no longer names a provider.
- **Re-test of the fixes (Sonnet, 2026-12-02)**: nine fix groups confirmed with real presses; the rest fixed after it: the refund banner of an order paid by hand no longer names a provider, the story lines of the order card and the "Off the shelf" rows wrap instead of being cut, the six source boxes add up to the "visits in the last hour" tile, a provider box says "Chosen / Refused / Refunded / Asked / Paid" after its last event and "N payments to look at, last 10 min", the order card says "Placed 38 s ago" like the stream. "Picked" on Fulfilment does give a line (kind Plugin, the Warehouse plugin wrote it); the tester looked under the other kinds.
- **Known and kept**: All stores shows 10 lines a page (two-line rows), one store 12. "Orders today" and "Sales today" count a refunded order on every board alike (gross sales; the refund shows in the money cards of the Overview).
- **Left as it is**: the sample world brings 30 new orders a store and then stops (about 12 minutes in Kiln & Co.), so stock never runs out by itself; visitors, carts, parcels and reviews go on. A second browser tab has its own sample world.


## The phone, six boards (2026-12-02)

One phone app drawn on six boards, four phones a board: `Mobile` (the day), `MobSell` (selling), `MobCat` (catalogue), `MobBuy` (buyers and offers), `MobSet` (set-up), `MobExt` (extend and stores).

- The frame is shared: `kit2/phone_head.html` and `kit2/phone_tail.html` (status bar, header, chips, "More" sheet, bottom bar, caption). A page writes `<phones>` ... `</phones>` around its screens and `<phoneboards/>` for the card that lists the six boards.
- `kit2/data/phone.js`: `D.PHONE_SCREENS` (screen id to phone board, tab, big board, name), `D.PHONE_BOARDS`, and `D.phoneKit(H, {here, def})` with `scr`, `id`, `to`, `jump`, `frame`, `back`, `under`, `more`, `cap`, `boards`. A screen lives on one board; `K.jump` leads to a screen of another phone board with a hint, so the press goes on there.
- A phone screen writes the same shared-store keys as its big board, so both always agree. Lists are the gervaz table in its card shape; a form is a full sheet or a wizard inside the phone.
- The contract for a phone board is `kit2/BRIEF-phone.md`; `kit2/phone_gen_example.py` is the generator that wrote `MobSell` (an example of the markup).

## Owner rules of 2026-12-02 (late), built into the kit

- **Every board says its mishka_gervaz shape.** `kit2/shapes.py` holds one entry a board (table, form, custom template, what has to go into gervaz). `build.py` puts the short label in the dark design bar; `layout.py` draws the card "Every board is built with mishka_gervaz" on the Map with the list "Goes into gervaz for this design" (saved views, export, edit in the row, drag to reorder, lanes, review step, read mode, head cards). A new board needs an entry there.
- **AI only through Mishka Automation.** `kit2/data/auto.js` (`D.AUTO` tasks per place, `D.auto(H, {place, store, about})`) and the macro `<auto/>` (page value `au`). The button shows only where the plugin `automation` is on; its form starts a workflow and says where the draft lands; nothing changes until a person accepts. On Overview, Reports, Product, Product editor, Order, Return, Customer, Segments, Discount, Emails, Cart, Carts, Stock.
- **Saved views.** `kit2/data/views.js` (`D.views(H, board, {keys, cur, ready, count, also})`) and the macro `<views/>` (page value `vw`). Shared key `views` {'store:board': [...]}. A ready view with no row is not shown.
- **Reports** (`kit2/pages/Reports.page`, menu Overview > Reports): ready reports are saved choices of what to count and how to split it, over the same numbers as the Overview (`D.dash`); "Save this report" uses the saved views; a schedule sends a file by the CMS mailer (shared keys `repMade`, `repOff`); plugins add reports (slots `commerce:reports:kinds`, `commerce:reports:splits`).
- **What the other platforms have.** `kit2/BRIEF-additions.md` is the contract of the lanes that added it to the big boards (orders, catalogue, buyers, set-up).

## What the four lanes added (2026-12-02, late)

Each lane kept its own data file and its own prefix for shared-store keys.

- **Orders (`kit2/data/add_orders.js`, keys `a…`)**: change an order after it is placed (`ord[id].aDue`), the risk of a payment (`D.aRisk`, `aRisk`, held when the store setting `riskHold` says so), invoice and numbered credit notes (`aCn`, `D.aDocs`), test orders (`D.A_TESTS`, in no number), a comment that names a CMS user, pickup at the shop (`aPick`), a return as the buyer asks for it (`rtMeta`, `D.aRet`, `D.aRetDo`). A refund of a return is written on its order by `D.retSet`.
- **Catalogue (`kit2/data/add_catalog.js`, keys `b…`)**: the sold-out answer (stop, pre-order, "tell me when it is back": `bSold`, waiting buyers through `D.bWaitOf` and `D.waiters`), related products (`bRel`), a set of other products (`bSet`; `D.sim` gives a set the stock its parts allow), the state of each language (`bLang`), the bulk edit grid on Products, places that hold stock (`bPlaces`, `bAt`).
- **Buyers (`kit2/data/add_buyers.js`, keys `c…`)**: store credit as a ledger (`credit`, `D.creditOf`), tax number and "no tax" (`cust[id].taxfree`), merge and erase (`D.buyersNow` is the list every board reads, `D.buyerId` follows a merge), send their data (`cPriv`), many codes at once, the reminder rule (`cRemind`), gift cards as a plugin.
- **Set-up (`kit2/data/add_setup.js`, keys `d…`)**: pickup places and local delivery on Shipping, business buyers on Tax, policy pages, search and filters, product feeds, visits and tags on Storefront, the risk hold and the privacy line on Settings, record types on Custom fields, "Bring a shop over" on Stores (only where Mishka Migration is on), five more emails and the campaigns card on Emails.

## Rules the plan review added to the kit (2026-12-02, late)

- **Every built-in rule belongs to one store.** `cartRules`, `shipRules`, `retRules` and `cRemind` are kept as `name@store` by the runtime (`PER_STORE` in `build.py`, `raw()` / `store()` / `put()` in `runtime.js`): a page reads and writes the plain name and gets the store it is in. `D.builtRules(S, sid)` reads the store asked for and gives `key: 'name@store'`. In All stores these switches are locked ("Each store has its own. Open one store to change it.").
- **Event names.** A place on a page is `commerce:<page>:<place>`; what runs before Commerce does something is `commerce:<record>:before_<verb>`; what happened is past tense. `D.EVENTS_IN` follows it.
- **One switch for one thing.** "Take the money when the order is placed" is `cfg.autoCapture` on Payments, Settings and Rules.
- **Import and export on every board**, also on Settings and Custom fields.
- **`kit2/shapes.py` says what the page really is** (the plan writers compared each entry with its page).
- **A final action has no Undo** (refund, an email sent, a label bought, erase, merge, a key revoked): its confirm says it cannot be taken back.

## The last two fix lanes (2026-12-02, night)

- **Final actions** (Order, Orders, Fulfilment, Shipment, Returns, Return, Carts, Cart, Customer, Customers, Developers and the phone): one confirm that ends with "This cannot be taken back.", a toast without Undo. `D.retDo`, `D.aRetDo`, `D.mergeForm` carry the shared texts. Approve, "It came back" and "Send another one" of a return keep their Undo (a decline and store credit changed by hand are final since the `fk` lane, below).
- **Rules**: "New rule" and "Edit the rule" take one to three conditions and one to three steps; `D.ruleDo(store)` is the list of steps.
- **Languages**: a rate typed by hand per currency while the daily rates are off (`cfg[store]['sRate:<CODE>']`).
- **Discounts**: start (now, a day, draft) and end dates on the new and the edit form (`D.discEnds`, `D.discDayCheck`, `D.discEndCheck`, `D.discStateAt` in `data/ops.js`); the kit has no date field, so a day is typed year-month-day.
- **Segments**: search and "Show more". **Customers**: an email is unique inside one store. **Payments**: failure reasons are counted per failed payment (`D.failsOf`, `D.failWhy` in `data/pay.js`).
- **One return, one code**: the phone runs a return with `D.aRetNext` / `D.aRetDo`, like the big page. **A pickup order** reads the same in every list (`D.orderRow` is wrapped in `data/add_orders.js`). **Stock events** are `commerce:stock:ran_low` and `commerce:stock:came_back`.
- **After the last click-test:** `D.undoOwn(H, was, keys)` (`data/ops.js`) is the Undo of an order or a return: it takes back only its own change and leaves a value that changed again since. `D.aFul(o, S)` gives the words of a pickup order for every list and the phone, `D.aRetPill(r, S, rules)` the pill of a return, `D.failN(sim, sid)` / `D.failAll(sim)` (`data/pay.js`) the one count of failed payments. Shipment, Fulfilment and Mobile hand over by the tracking email rule of the store: rule on, one confirm and no Undo; rule off, no confirm and an Undo. "New rule" in All stores starts with the store.
- Built since (fix lane `fk`): the product editor draws a field of the kind Record as a select of the records of its type (with None); the custom field values and the record picks are in the draft and saved on the product (`prod[id].cf`, `prod[id].dPick`, read by `D.cfieldVal` and `D.dsTypes`, `D.dsPickAt` in `data/add_setup.js`), and Save has an Undo. An order line of a set takes and holds its parts (quantity times the count of each part) in the one stock build of `data.js` (`partsOf`), so a set holds nothing of its own. A move between two places writes one line "Moved N from A to B" in the stock log (`D.bMoveDo` in `data/add_catalog.js`, `S.moves`, reason `Moved`); its Undo puts the units back and takes out only its own line. Declining a return is final (`D.retDeclineAsk`, `D.retDeclineText` in `data/ops.js`, on Return, Order and MobSell), and so is store credit changed by hand (`D.creditSet`, `D.creditAsk`, `D.CREDIT_FIX` in `data/add_buyers.js`, on Customer and the MobBuy chips). The admin's own texts say "page", not "board".
- After the tester of `fk`: each custom field kind is drawn as what it is and checked by `D.cfieldCheck(f, val)` (`data/custom.js`; a required field left empty stops Save), files come from `D.CFIELD_MEDIA`, sample values that must agree with a record from `D.CFIELD_FIX`; One product has a "Custom fields" card; `D.stockIn(r, tab)` (`data/catalog.js`) is the one Low and Sold out count of Stock and the phone; `D.bSetBatch` / `D.bSetBatchText` (`data/add_catalog.js`) refuse a set while a batch holds the product; a decline is the form `D.retDeclineForm` (reason up to 300) and the buyer's words come from `D.retWords` (`data/ops.js`); a declined or closed return shows what happened and hides actions that do nothing.

## The plan (2026-12-02)

The feature plan is in the private repo `mishka-group/mishka_commerce`: #1 plan, #2 research (comments), #3 what every page shares, #4 to #18 stages C0 to C14, #19 to #22 needs of gervaz, the CMS core, the payment SDK and Automation, #23 to #69 one issue a page with its pictures. The sources that wrote the stage and shared issues (`pages.py`, `gen_plan.py`, `gen_design.py`, the brief for page issues, `file_issues.py`) are in `plan/` beside the kit, with the issue bodies as they were filed in `plan/out/`.
