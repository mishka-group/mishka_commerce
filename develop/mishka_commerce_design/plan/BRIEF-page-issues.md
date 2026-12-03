# Brief: write the page issues of the Mishka Commerce plan

Mishka Commerce is a shop inside Mishka CMS (an Elixir, Ash, Phoenix LiveView CMS). Its admin is drawn as 47 boards of a design kit, with real connected sample data. The feature plan goes into the private repo `mishka-group/mishka_commerce` as issues: #1 plan, #2 research, #3 shared design, #4 to #18 stages C0 to C14, #19 to #22 needs of other repos, #23 to #69 one issue per page. You write the page issues named in your task, one markdown file each. A developer who never saw the design must be able to build the page from your issue and its pictures.

`S` below is `/private/tmp/claude-502/-Users-shahryar-Documents-Programming-Elixir/40b150d7-e07d-4de3-ad4c-cc26b1f23054/scratchpad`. `K` is `/Users/shahryar/Documents/Programming/Elixir/mishka_commerce/develop/mishka_commerce_design/kit2`.

## Read first (in this order)

1. `S/plan-research/issues/fs_26.md` and `S/plan-research/issues/fs_31.md`: two page issues of the File seller plan the owner accepted. **Your issues have this shape, this depth and this plain wording.**
2. `S/plan/out/003-design.md`: what every page shares (menu, how pages connect, top bar, live topics, shared patterns, the gervaz shape of every page, the plugin points). Do not repeat it in a page issue: point to #3.
3. `S/plan/pages.py`: the numbering. `PAGE_NO[file]` is the issue number of a page, `STAGE_NO[stage]` of a stage, `NEED` of the four needs issues. Every page or stage you name gets its number from here, never guessed.
4. `S/plan/out/001-plan.md` and the stage file of each of your pages (`S/plan/out/0NN-stage-C<n>.md`).
5. `S/plan-research/REPORT.md` sections 2.6 (admin pages with mishka_gervaz), 3 (CMS services to reuse), 4 (mishka_installer events), 5 (mishka_pay), 6 (Mishka Automation). Use the real names from there (`MishkaCmsCore.Notify.deliver/2`, `MishkaGervaz.Domain`, form modes `:standard`, `:tabs`, `:wizard`, ...).
6. For each page: `K/pages/<File>.page` (the source of the board: `@@meta`, `@@actions`, `@@main` markup, `@@js` the model). Lines are very long: read with small python scripts that print slices, or grep with `-o` and a window (`grep -o '.\{0,200\}H.forms.\{0,1200\}'`). Read all of it, one page at a time. Then the data it uses in `K/data/*.js` and `K/data.js` when a rule is decided there (search the function name), and the page's entry in `K/shapes.py`.
7. `K/GUIDE.md` only if a kit name is unclear (`H.act` = a change of the shared store with a toast and Undo; `H.forms.x` = a form; `H.go` = open another page; `<slot0 n="..." what="..."/>` = a plugin point; `<io/>` = Import / Export; `<auto/>` = the "Ask Automation" button; `<views/>` = saved views; `D.plugOn(S, store, plugin)` = that part exists only when the plugin is on; `sim.all` = All stores; `sim.master` = the owner of the install; `mode: cloud` = hosted on Mishka Cloud).

## What you write

One file per page: `S/plan/out/<NNN>-page-<File>.md`, where NNN is the issue number with three digits (for example `026-page-Orders.md`). Line 1 is the title, line 2 is `---`, the body follows.

Title: `Page: <menu name from pages.py>: <the sentence from pages.py>`.

Body, in this order (the same headings as the File seller page issues):

- First line: `Part of #<stage>, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.`
- `## What it is for`: three to five lines. Who uses it, what they come to do, what it replaces in the shop platforms people know when that helps.
- `## Where it sits`: the menu place, the route (`/admin/dashboard/commerce/<route from pages.py>`), the breadcrumb, what opens it and what opens from it (with issue numbers), the permission that shows it.
- `## What it holds`: numbered blocks from top to bottom, each with what it shows and where every number comes from. Name the columns of a table in order.
- `## Tabs and filters`: each tab with what it counts, each filter with its choices, the search fields, the ready saved views, the sort.
- `## Forms`: one table per form (`| Field | Kind | Required | Rule or help |`), from the form's definition in the source (every field, its limits, its checks), then what Save does, what it writes and the toast text. Say the form mode in gervaz words (standard, tabs, wizard; page, drawer or sheet).
- `## Actions`: every button, row action and bulk action: what it does, its confirm, its undo, its permission.
- `## States`: loading, empty, nothing found, every status pill with its meaning, errors, the store admin view (what is locked and the line that says who can), All stores (what changes).
- `## Live`: the topics of #3 it listens to and what moves on the page.
- `## Rules`: the business rules the page enforces, numbered, each one testable (limits, who may, what cannot be undone, money and stock arithmetic).
- `## Data`: `Reads`, `Writes`, `Aggregates`, in resource names from the list below; a count that is shown comes from one aggregate, said here.
- `## How to build it`: the gervaz shape (from `shapes.py`: table, form mode, custom template, what waits for #19), streams and async reads, how few queries a load makes, Oban jobs for long runs, the installer events it calls (the plugin points on the page, by name, and what a plugin gets and returns), the Automation trigger events and step types it gives when it gives any, then the list of tests.
- `## Depends on`: stage and page issues by number, needs issues (#19 gervaz, #20 core, #21 payment SDK, #22 Automation) when the page waits for one.
- `## Decisions taken in the design`: what the design decided that a builder could otherwise do differently (five to ten bullets).
- `## Done when`: checkboxes a tester can tick.
- Last, exactly these two lines:

```
<!-- design-pictures:start -->
<!-- design-pictures:end -->
```

A phone page (`Mob*`) keeps the same headings; "What it holds" goes screen by screen, "How to build it" says how the big page of the same thing becomes narrow (table as cards, form as a sheet, bottom bar), and it points to the big page's issue for rules and data instead of repeating them.

## Names every writer uses (so the issues agree)

Ash domain `MishkaCommerce`. Every resource has `site_id` (a store is one site); money is an integer in minor units with a currency. Resources: `Product`, `Variant`, `OptionType`, `ProductText` (per language), `Photo`, `Bundle`, `Collection`, `CollectionRule`, `Location` (a place that holds stock), `StockLevel`, `StockMove`, `Batch` (stock on its way), `BackInStockRequest` (tell me when it is back), `Document` (invoice, credit note), `TrackingEvent`, `Carrier`, `LocalDelivery` (one rule a store), `Box`, `Consent`, `PrivacyRequest`, `DiscountCode`, `Cart`, `CartLine`, `CartReminder`, `Order`, `OrderLine`, `OrderEvent` (the timeline), `FlowStep` (the order flow of a store), `Shipment`, `ShipmentLine`, `ShippingZone`, `ShippingRate`, `PickupPoint`, `Return`, `ReturnLine`, `Customer`, `Address`, `CustomerNote`, `StoreCredit` (a ledger), `Segment`, `Discount`, `DiscountUse`, `GiftCard`, `TaxRegistration`, `EmailTemplate`, `Rule`, `CustomField`, `RecordType`, `ApiKey`, `Webhook`, `WebhookDelivery`, `SavedView`, `ReportSchedule`, `StoreProfile` (the settings of one store, through `Settings.define/3` where it is a plain setting). Payments, refunds, payouts, provider accounts and tax amounts are read from the payment SDK `mishka_pay`, never copied into a second truth. Plugins are plugins of mishka_installer. Logs are Activity of the CMS, notices the notification centre, emails the CMS mailer, people and roles the CMS's.

Permissions: `admin:dashboard:commerce:<area>` with the areas `catalogue`, `stock`, `order`, `refund`, `delivery`, `return`, `customer`, `discount`, `payment`, `payout`, `storefront`, `settings`, `extend`, `developer`, `store`, `plan`, `erase`. A master has all of them in every store.

Installer events: a plugin point drawn on the page keeps its name from the source (`commerce:<page>:<place>`). A step that a plugin may stop is `before_<verb>` (for example `commerce:order:before_refund`), a thing that happened is past tense (`commerce:order:refunded`). Help from a model is only the "Ask Automation" button: it starts a Mishka Automation workflow and the draft comes back for a person to accept; Commerce calls no model itself.

## Rules of the writing

- Only what the source shows. Never invent a field, a column, a limit or a number. When the design leaves something open, write it under "Decisions taken in the design" as `Open: ...`.
- Plain short words, for a tester and a builder. No em dash, no en dash. No "the design shows", no "the board": write about the page as if it exists.
- Do not write the sample data (store names, people, amounts) except as a short example where a rule needs one.
- Never write a link to the design canvas, a local path, or the words Iran or Persian.
- Issue numbers only from `pages.py`. Code names in backticks.
- Length: 110 to 160 lines a page issue, like the two models. A long form is worth its table; a paragraph of praise is not.

## Working rules

- You only read under `K` and `S/plan-research`; you only write your own files in `S/plan/out/` and notes in your own scratch folder (given in your task). Run no build, no check, no test: the machine is short on memory and other writers are working in `K`.
- Do not name any file `REPORT.md`.
- When all your files are written, read each once more against its page source for a field or action you missed, then answer with: the files written, per page the three things you were least sure of, and anything in the source that contradicts #3 or the names above.
