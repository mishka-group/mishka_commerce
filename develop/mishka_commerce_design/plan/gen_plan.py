"""Writes the plan issue, the research record, the stage issues and the four "needs" issues as markdown files in out/.
Numbers are the ones the issues get when they are made in this order in the empty repo (see pages.py)."""
import pathlib
import pages as P

OUT = pathlib.Path(__file__).parent / "out"
OUT.mkdir(exist_ok=True)
S = P.STAGE_NO
N = P.NEED
PG = P.PAGE_NO


def pages_of(stage):
    return [p for p in P.PAGES if p[3] == stage]


def refs(stage):
    return ", ".join(f"#{PG[p[0]]}" for p in pages_of(stage))


# ---------------------------------------------------------------- the plan
rows_pages = "\n".join(f"| {p[1]} | #{PG[p[0]]} | {p[3]} (#{S[p[3]]}) | {p[4]} |" for p in P.PAGES)
NEEDS_OF = {"C0": "nothing", "C1": "C0", "C2": "C0", "C3": "C1", "C4": "C1, C2, C3", "C5": "C4", "C6": "C5", "C7": "C5, C6", "C8": "C4, C5", "C9": "C5, C2", "C10": "C5", "C11": "C5", "C12": "C2", "C13": "the pages it shows", "C14": "C1, C5, C8"}
rows_stages = "\n".join(f"| {i + 1} | {s[0]}: {s[1]} | #{S[s[0]]} | {NEEDS_OF[s[0]]} | {refs(s[0]) or 'none of its own'} |" for i, s in enumerate(P.STAGES))

plan = f"""> A shop that lives inside Mishka CMS: one install, many stores, each store with its own payments. It is a Mishka CMS extension built on mishka_installer, mishka_gervaz, mishka_pay and, where a store has it, Mishka Automation. The research is in #{P.RESEARCH}. What every page shares (menu, how pages connect, live updates, forms, the phone) is in #{P.DESIGN}. Every page has its own issue with the pictures of its design.

## What it is

Mishka Commerce turns a site of Mishka CMS into a shop. A store is one site: its own products, orders, buyers, payment keys, languages and currency. An agency runs many stores on one install and sees them together as a master; a shop owner sees one. It is open source, and the same code runs as a hosted service on Mishka Cloud. Every area is a plugin point of mishka_installer, so a shop is changed by adding a plugin, not by forking.

The aim, in the owner's words: simpler than the shop platforms people know, with more options. One obvious way to do a thing, plain switches before settings pages, and what others sell as a paid app is part of Commerce or one plugin away.

## What it covers

| Area | In the plan | Later, as a plugin |
|---|---|---|
| Catalogue | products with options and variants, bundles, collections by hand or by rule, stock with places, pre-order and "tell me when it is back", one state per language | digital goods, subscriptions (on the entitlements and plans of mishka_pay) |
| Storefront | shop blocks for the page builder and installer-made CMS pages, search and filters, product feeds, policy pages | themes beyond the kit |
| Cart and checkout | the cart, the hosted or embedded checkout of mishka_pay, delivery choice, discounts, left carts with a reminder rule | other checkouts |
| Orders | an open order flow, change an order after it is placed, risk of a payment, invoice and credit note, test orders, staff notes | |
| Delivery | zones and rates, pickup at the shop, local delivery, fulfilment lanes, shipments followed to the door | parcel labels, live courier rates, warehouse steps |
| Returns | a return from the buyer's own order page, one flow to decide, receive and refund, to the way they paid or as store credit | |
| Buyers and offers | customers, segments that fill themselves, discounts and many codes at once, store credit, tax number, send-my-data and erase | gift cards, loyalty points, reviews |
| Money | providers per store, a platform fee where Mishka Cloud moves the money, tax by the provider's tax service, payouts | accounting export, other tax services |
| Numbers | the Overview as CMS dashboard widgets, a live view, reports that are saved, sent on a schedule and exported | reports of plugins |
| Running the store | languages of the site, currencies, emails per language, settings as switches, custom fields and record types, rules | newsletters and campaigns |
| Extend | every area a plugin point, the Extend page, API keys and webhooks, triggers and steps for Mishka Automation | |
| Many stores, Cloud | stores of the install, one store with its set-up steps, plan and usage | |
| Phone | every menu page on a narrow screen: tables as cards, forms as sheets | a native app |
| In and out | import and export on every page in the shapes of the API, bringing a shop over from another platform | ERP connectors (SAP, direct store delivery) |

**Never in Commerce itself** (a plugin may add them): a warehouse management system, a point of sale, price lists for business buyers, a marketplace of many sellers, a tax engine of its own, an AI of its own.

## Pages and their issues

| Page | Issue | Stage | Reached from |
|---|---|---|---|
{rows_pages}

What all pages share is #{P.DESIGN}. A page issue is the single source of truth for that page and wins over the design.

## Stages and order of work

| Order | Stage | Issue | Needs | Pages |
|---|---|---|---|---|
{rows_stages}

Work goes one small testable step at a time. A page that belongs to a stage shows only the parts that stage has built; a later stage adds its part to an earlier page and says so in its steps. A stage is done when its "Done when" list is proven and its page issues are closed.

## What others must add first

| Need | Today | Where |
|---|---|---|
| Saved views, export of the rows, edit in the row, drag to reorder, a lanes template, a review step in a wizard, a read mode, head cards above a table | not in mishka_gervaz; a view is written in code, a detail page and lanes are custom templates | #{N['gervaz']} (issues go to mishka_gervaz, so every extension gets them) |
| The customize mode of the dashboard (drag, hide, card library) as a part another page can use; mail attachments | the mode lives in the dashboard page itself; the mailer sends no attachment | #{N['core']} (issues go to mishka_cms_core; the core stays a container) |
| Payment not by card: cash on delivery, bank transfer, pay at pickup; a fuller second provider | the SDK has two providers, one of them small, and no offline payment | #{N['pay']} |
| "Ask a model" for an extension, with a job name and a draft as the answer | planned in Mishka Automation, not built; triggers, steps and signals exist | #{N['automation']} |

Nothing in the core, the host or another package names Commerce. Removing the package removes everything.

## Rules that hold for every stage

- **Use the CMS.** Logs are Activity (AshEvents with the extension's event log, or an `activity:sources` source). Notices go through `MishkaCmsCore.Notify.deliver/2`. Emails go through `MishkaCmsCore.Mail`, each store through its own mail provider. People and permissions are the CMS's; a page gate is `admin:dashboard:commerce:<area>`. The Overview cards are `MishkaCmsCore.Dashboard.Widget` widgets. Search is `topbar:search`, the bell is `topbar:needs`. Commerce builds none of these again.
- **Every row belongs to one store.** Attribute multitenancy on a private `site_id`, given by one policy fragment per permission area. A master reads All stores through `:master_read` and changes one store; every form works for a master (with a store choice) and for a store admin.
- **Plugin points, not hard code.** Wherever a shop may want other logic, Commerce fires a mishka_installer event: `before_<verb>` when the answer is read, a past tense when it is a notice. All names are written once in `MishkaCommerce.Events`. A point that cannot run, raises or runs out of time refuses the action; a failing plugin is never the same as no plugin.
- **mishka_gervaz for every table, form and page that is shown.** Tables by streams, reads async, page by page. A wizard, a tabs form or a standard form before a custom one; a custom template only for what gervaz cannot draw, and what many extensions would need goes into gervaz (#{N['gervaz']}). Each page issue names its shape.
- **Payments only through mishka_pay.** Keys per store, sealed, with a test and a live set. Tax is the provider's tax service. Money is an integer in minor units with its currency.
- **AI only through Mishka Automation.** Commerce names a job ("write the product text"), Automation runs it and hands back a draft a person accepts. Automation is an optional dependency: without it, nothing of it shows (#{N['automation']}).
- **Open order flow.** The steps of an order are a list a plugin can add to, and each step can start Automation workflows (#{PG['Flow']}).
- **Import and export on every page**, in the shapes of the API, with formats and targets as a plugin point (#{S['C14']}).
- **Public pages are kit components plus installer-made CMS pages**, never a public LiveView. Public routes are for actions only.
- **Ash and its ecosystem to the maximum, before any code of our own.** Data, rules and work are Ash resources, actions, policies, calculations, aggregates and notifiers; jobs are AshOban; the log is AshEvents; the API is the Ash JSON:API layer the CMS already ships. Something is written by hand only when nothing in Ash or its family does it, and the issue says why. Migrations only from `mix ash.codegen`.
- **Every part is a mishka_installer plugin**, as in the other Mishka systems: each area of Commerce registers through mishka_installer, can be switched off, and is extended through its events.
- **guarded_struct instead of a plain struct, everywhere**: every resource input, every embedded or structured value, every options map and every struct Commerce makes is a guarded_struct with its validation and sanitising. No bare `defstruct`.
- `Phoenix.LiveView.JS` before a JS hook, no `rescue` on a hot path, count the queries a change adds.
- **Tests against the real thing**: the provider's sandbox for payments, no sleeps, the truth test once before a payment stage is called done. Locally only touched tests; the full run on GitHub CI.
- **No backward compatibility** code: first release, fresh installs.
- **Licence: Apache-2.0 with REUSE** (owner, 2026-12-02), set up when coding starts (#{S['C0']}). No licence screens in the admin.
- **Version 0.0.1.** Every issue of this plan is in the milestone 0.0.1. No Elixir project is started yet: this repo holds the plan until the owner says to start.
- **Before coding starts** the agent structure and rules of Mishka Automation come here first (`AGENTS.md`, `FRICTION.md`, the glossary, the rule files, the skills), fitted to Commerce (#{S['C0']}). Not now.

## Open with the owner

1. **Plan values on Mishka Cloud.** The design shows samples: Free at 0 with 10 products, Hosted store at 79 a month, a fee of 1% of the payments Cloud moves and none on cash or bank transfer. They are placeholders.
2. **The Storefront page.** The page builder already edits the shop pages. The design keeps one Storefront page for the shop blocks, search, feeds and policies; say if it should shrink to a list of links.
3. **Where offline payment lives**: a provider plugin of mishka_pay (my choice, so every extension gets it) or inside Commerce (#{N['pay']}).
4. **The phone** is the same admin on a narrow screen (gervaz tables as cards, forms as sheets), not a native app.
5. **Labels and milestones.** The labels are `plan`, `stage`, `page`, `design`, `research` and `needs`; every issue is in the milestone 0.0.1.
6. **The first release.** The business review says: sell catalogue, cart to order, fulfilment, storefront, admin, discounts, shipping, delegated tax, stock and API first. That is stages C0 to C8; C9 to C14 can follow in any order after C5.
"""
(OUT / "001-plan.md").write_text("Plan: Mishka Commerce, a shop inside Mishka CMS: one install, many stores, each with its own payments\n---\n" + plan)

# ---------------------------------------------------------------- research record
research = f"""Part of #{P.PLAN}.

The research the plan stands on. Each piece is a comment on this issue, so the plan needs no local file.

- **Other shop platforms**: what a shop owner expects that the first design did not have (change an order after it is placed, risk of a payment, saved views, back in stock and pre-order, reports, tax number, product feeds, tags with consent, search set-up, related products, pickup and local delivery, credit note, policy pages, customer merge, bundles, record types, a state per language, test orders, a bulk edit grid, bringing a shop over), where the others are too complicated, and what stays a plugin.
- **mishka_gervaz**: what it gives (table, filters, tabs with counts, row and bulk actions, forms as standard, tabs and wizard, drawer and sheet, templates, UI adapters, field types) and what it lacks for this design.
- **How an extension is built today**: the File seller as the newest pattern (domain, policy fragment and store, installer plugins, seed parts, provision, routes, gervaz tables and forms, custom templates, kit and CMS pages, settings, permissions, gettext, database rules).
- **CMS services to reuse**: Activity, the notification centre, dashboard widgets, the mailer, permissions, the store switch, search, languages.
- **mishka_installer**: how a plugin point is called, ordered, halted and made safe.
- **mishka_pay**: what a shop gets from it and what is missing.
- **Mishka Automation**: step types, trigger events, signals, templates, and the planned "ask a model" call.
- **The business review** the owner gave: who buys, what is sold first, what is never built.

## Done when
- [ ] Each piece is a comment here, with local paths taken out.
"""
(OUT / "002-research.md").write_text("Research: the shop platforms compared, what mishka_gervaz can build, how a Mishka extension is made\n---\n" + research)

# ---------------------------------------------------------------- stages
STAGE_BODY = {
 "C0": ("An empty but real extension inside a Mishka CMS site, and every gap of the CMS, gervaz, the payment SDK and Automation filed where it belongs.", [
    "Make the extension with the Igniter tasks, shaped like the File seller: the Ash domain `MishkaCommerce` with `MishkaGervaz.Domain`, `application.ex` with `plugins/0` grouped by event, the repo, `Provision`, `Permissions`, `Events`, `PluginRun`.",
    "One policy fragment per permission area that gives a resource its policies and its store (`site_id`, `:master_read`); the tenant test, the authorizer task and the schema test from the first resource on.",
    "Plugins: `installer:extension:install`, `installer:seed` (parts `pages` and `samples`, samples never in a production build), `sidebar:menus` with the menu of #" + str(P.DESIGN) + " (two levels, counts), `settings:register`, `topbar:search`, `topbar:needs`, `sidebar:status`, `doctor:checks`, `activity:sources`, `dashboard:widgets`.",
    "Permissions `admin:dashboard:commerce:<area>` for catalogue, stock, order, refund, delivery, return, customer, discount, payment, payout, storefront, settings, extend, developer, store, plan, erase.",
    "An empty Overview page and the Settings page with its first section; other parts arrive with their stages.",
    "The event log (AshEvents) for the extension, so every tracked resource shows in Activity with no wiring in the core.",
    "File the needs: #" + str(N['gervaz']) + ", #" + str(N['core']) + ", #" + str(N['pay']) + ", #" + str(N['automation']) + ", each as issues in the repo they belong to, linked back here.",
    "Before the first line of code (not now, when coding starts): bring the whole agent structure and rules of the Mishka Automation repo here and fit them to Commerce: `AGENTS.md`, `FRICTION.md`, the glossary, the rule files, the skills (`mishka-code-design`) and `usage-rules.md`.",
    "Licence, when coding starts: Apache-2.0 with REUSE. `LICENSES/Apache-2.0.txt`, `REUSE.toml`, an SPDX line in every file, `reuse lint` in CI.",
    "CI by the shared Mishka workflow. The package starts at version 0.0.1.",
 ], [
    "The host compiles with the extension; the menu entry Commerce shows for a master and for a store admin and opens an empty Overview.",
    "A resource made in one store cannot be read from another; a master reads both through All stores (tenant test).",
    "Each need has its own issue where it belongs, linked here, with an owner decision where one is needed.",
 ]),
 "C1": ("A store has products a person can make, find, change and count.", [
    "Resources: `Product`, `OptionType`, `Variant` (SKU, price, compare-at price, cost, barcode, weight), `ProductText` per language, `Photo`, `Bundle`, `Collection`, `CollectionRule`, `Location` (a place that holds stock), `StockLevel`, `StockMove`, `Batch` (on its way), `BackInStockRequest` (tell me when it is back), related products.",
    "Stock rules: \"to sell\" is the shelf minus what open orders hold; a batch is received; a count of the shelf corrects it; a move between places. Each change is a StockMove, never an edited number.",
    "When sold out: stop, pre-order with a ship-by date and a cap, or \"tell me when it is back\" with the emails sent when a batch is received.",
    "Collections by hand or by rule, computed live; drag to reorder where the order is by hand.",
    "The product editor as a gervaz form: `:wizard` for a new product (each step saves a draft), `:tabs` for an existing one; the variant matrix as a custom field type.",
    "One state per language (live, draft, not translated) on the language editions of the CMS.",
    "The bulk edit grid and the saved views of Products and Stock (needs #" + str(N['gervaz']) + ").",
    "Events: `commerce:product:before_publish`, `commerce:product:published`, `commerce:stock:before_move`, `commerce:stock:ran_low`, `commerce:stock:came_back`, `commerce:collections:rules` (a rule kind of a plugin), `commerce:product_edit:sections`, `commerce:product_edit:kinds`.",
    "On Mishka Cloud the product cap of the plan is asked from the plan (#" + str(S['C12']) + "), never hard coded here.",
 ], [
    "A product with three options and its variants is made in the wizard, published, and shows in Products, Stock and its collection by rule.",
    "Two orders cannot both take the last unit (a test with two processes).",
    "A bundle's stock follows its parts; a move between places keeps the total.",
    "A plugin refuses a publish through `commerce:product:before_publish`, and a failing plugin also refuses it.",
 ]),
 "C2": ("A store can take money: its own provider keys, a test mode, and tax worked out by the provider.", [
    "The `mishka_pay:credentials` plugin: keys per store and per slot (test, live), sealed in the store's settings.",
    "Payments page: providers as cards with their health; one provider as a tabs form made from the provider's own settings struct; a test payment panel.",
    "Tax page: the switch for the provider's tax service, prices with or without tax, registrations, the tax number of business buyers, buyers marked \"no tax\".",
    "The webhook route per store behind the extension gate, with the inbox and replay of mishka_pay.",
    "On Mishka Cloud: the connected account and the platform fee, shown only in Cloud mode.",
    "Offline ways to pay (cash on delivery, bank transfer, pay at pickup) as #" + str(N['pay']) + " decides.",
    "Events: `commerce:payments:providers`, `commerce:provider:methods`, `commerce:tax:before_calculate`, `commerce:tax:services`.",
 ], [
    "A store connects a sandbox account, and a test payment goes through and shows on the page (truth test against the provider's sandbox).",
    "The keys of one store are never used for another (test).",
    "A webhook with a wrong signature is refused and listed; a replay handles a missed event once.",
 ]),
 "C3": ("A visitor sees the shop: pages made by the installer from shop blocks, in the languages of the site.", [
    "The kit bundle of shop blocks for the page builder: product card, product grid, product page parts (photos, options, price, buy button, related products), collection page, cart, search box and results, filters, account pages (orders, addresses, returns).",
    "Installer-made CMS pages that hold them (shop, product, collection, cart, checkout thanks, account), found by their `extra` record so links survive a move; never updated after the owner edits them.",
    "Search and filters: what search looks at, which fields are filters, words that mean the same; the words that found nothing feed the report.",
    "Product feeds: a plain feed link in Commerce; each other format a plugin format.",
    "Policy pages (refunds, privacy, terms, delivery) as CMS pages from a starter text, linked in the footer and at checkout.",
    "Visits counted by the site itself without a cookie of another company; a tag of another company is a plugin and fires only after the visitor agreed in the cookie notice of the CMS.",
    "Languages and currencies: the languages are the site's; store texts are translated in the admin; fixed interface words come from the site's Gettext catalogue; currencies and rounding per store.",
    "Sitemap, share cards and page SEO through the events Blog uses.",
    "Events: `commerce:storefront:blocks`, `commerce:storefront:search`, `commerce:storefront:feeds`, `commerce:storefront:tags`, `commerce:storefront:policies`, `commerce:search:before_query`, `commerce:languages:markets`.",
 ], [
    "A fresh store shows its shop, product, collection and cart pages after the installer ran, in two languages and one right-to-left language.",
    "The owner moves and edits a shop page in the page builder; links still find it and a kit upgrade keeps the edit.",
    "No public page is a LiveView of the extension (a check in CI).",
 ]),
 "C4": ("A visitor fills a cart and pays; a cart that is left can be won back.", [
    "Resources: `Cart`, `CartLine`, `CartReminder`, with a hold on stock only at checkout.",
    "Checkout through mishka_pay (hosted or embedded): delivery choice from the zones, discounts, tax by the provider, the buyer's language.",
    "A paid checkout becomes an order exactly once (webhook and return can both arrive).",
    "Left carts: the list, one cart with why it stopped, \"make it an order\", and the reminder rule (first after 1 hour, 4 hours or a day; a second with or without a code; only to buyers who agreed to email; stop after two).",
    "Events: `commerce:cart:before_add`, `commerce:checkout:before_start`, `commerce:checkout:paid`, `commerce:cart:left`, `commerce:carts:recovery`.",
    "Triggers for Mishka Automation: a cart is left, a checkout is paid.",
 ], [
    "A buyer pays in the sandbox and one order exists, also when the webhook arrives twice (truth test).",
    "A reminder is never sent to a buyer who did not agree to email (test).",
    "A plugin changes a cart line price through `commerce:cart:before_add`.",
 ]),
 "C5": ("The shop owner sees every order, does everything to one order from one page, and decides the steps an order goes through.", [
    "Resources: `Order`, `OrderLine`, `OrderEvent` (the timeline, notes included), `FlowStep` (the order flow of a store), `Document` (invoice, credit note); payments and refunds are read from mishka_pay.",
    "The order flow as data: steps with who does them and a target time; a plugin adds a step on `commerce:order:steps`; each step can start workflows.",
    "Orders as a gervaz table with tabs and counts, filters, bulk actions, live rows, saved views, and New order as a wizard.",
    "One order as a detail template: steps, lines, payment, delivery, timeline from Activity, documents.",
    "Change this order: one form for lines, address and delivery, with the difference charged by a payment link or refunded; until it is packed.",
    "Risk of a payment from the provider, with the hold rule of the store and \"release\" or \"cancel and refund\".",
    "Test orders: marked, left out of every number, under their own view.",
    "Staff notes that can name a CMS user, who gets a notice.",
    "Events: `commerce:order:before_place`, `commerce:order:placed`, `commerce:order:paid`, `commerce:order:before_step`, `commerce:order:step_done`, `commerce:order:before_change`, `commerce:order:actions`, `commerce:orders:filters`, `commerce:orders:columns`, `commerce:orders:bulk_actions`.",
    "Triggers for Mishka Automation on every step of the flow.",
 ], [
    "An order moves through the flow of the store, including a step a test plugin added, and each move shows in Activity and on the Live view.",
    "A change that makes an order cheaper refunds the difference in the sandbox; one that makes it dearer sends a payment link (truth test).",
    "A high-risk payment is held when the store rule is on and released by a person.",
    "A test order changes no number on any page.",
 ]),
 "C6": ("An order reaches the buyer: by a carrier, by the shop's own delivery, or picked up.", [
    "Resources: `ShippingZone`, `ShippingRate`, `Carrier`, `PickupPoint`, `LocalDelivery` (one rule a store: postcodes or distance, price, smallest order), `Box`, `Shipment`, `ShipmentLine`, `TrackingEvent`.",
    "Shipping page as a settings page with tables: zones and rates (flat, by weight, free from an amount), carriers, pickup places, local delivery by postcode or distance.",
    "Fulfilment as lanes over the same live rows as Orders (needs the lanes template of #" + str(N['gervaz']) + "), with a list view.",
    "One shipment as a detail template: label, hand-over, tracking steps; a label is bought only for an order that can be packed.",
    "Pickup: \"ready for pickup\" with an email, then \"handed over\"; no label.",
    "Events: `commerce:shipping:rates`, `commerce:shipping:carriers`, `commerce:fulfilment:carriers`, `commerce:shipment:before_label`, `commerce:shipment:moved`, `commerce:shipment:actions`.",
 ], [
    "A zone with three rates gives the right price at checkout for a light, a heavy and a large order.",
    "An order is packed, handed over and delivered; the buyer gets each email once.",
    "A pickup order never asks for a label.",
    "A test carrier plugin adds live rates through `commerce:shipping:rates`.",
 ]),
 "C7": ("A buyer sends something back and gets the money or store credit, in one flow.", [
    "Resources: `Return`, `ReturnLine` (reason, photos).",
    "The buyer asks for a return on their order page (a kit component), within the return rules of the store.",
    "One return: decide, how it comes back (label by email, bring it to the shop, keep it), receive, refund to the way they paid or as store credit; a refund makes a credit note.",
    "A full refund before shipping ends fulfilment.",
    "Events: `commerce:return:before_accept`, `commerce:return:received`, `commerce:refund:before_send`, `commerce:refund:sent`, `commerce:returns:reasons`.",
 ], [
    "A return is asked for by a buyer, accepted, received and refunded in the sandbox, and the stock comes back (truth test).",
    "A refund as store credit shows on the customer and is spent at the next checkout.",
    "A return outside the rules is refused with the reason in plain words.",
 ]),
 "C8": ("The shop knows its buyers and makes them offers.", [
    "Resources: `Customer` (tied to the CMS user), `Address`, `CustomerNote`, `Consent`, `Segment` with rules, `Discount`, `DiscountCode`, `DiscountUse`, `StoreCredit` (a ledger), `PrivacyRequest`.",
    "Customers as a table with saved views; one customer as a detail template with orders, notes, credit, tax number, \"no tax\", and the privacy card (send their data, erase).",
    "Merge two customers, with what moves over.",
    "Segments that fill themselves from rules, with a live count, used by discounts, emails and Automation.",
    "Discounts: a wizard with choice cards; codes or automatic; many codes at once; what can be used together; a chart of use against cost.",
    "Events: `commerce:customer:before_merge`, `commerce:customer:erased`, `commerce:segments:fields`, `commerce:discount:kinds`, `commerce:discount:before_apply`, `commerce:customers:groups`.",
 ], [
    "A segment \"bought twice, nothing since 60 days\" counts the right buyers and a discount for it works only for them.",
    "500 single-use codes are made, exported, and each works once.",
    "An erase removes the name, email and addresses and keeps the orders for the books; it is in Activity without the erased values.",
 ]),
 "C9": ("The shop owner sees how the shop does, live and over time, and when the money reaches the bank.", [
    "The Overview: every card a `MishkaCmsCore.Dashboard.Widget`; arrange, hide and the card library through the customize mode of the CMS (needs #" + str(N['core']) + ").",
    "Aggregates kept by AshOban jobs so a card is one read; every number the same on every page that shows it.",
    "The Live view on PubSub: the map of the flow, the stream of what just happened, pause.",
    "Reports: ready reports as saved choices of what to count and how to split it, saved reports, a schedule that mails a file, reports of plugins.",
    "Payouts from the balance and payout calls of mishka_pay.",
    "Events: `commerce:overview:cards`, `commerce:overview:needs`, `commerce:live:events`, `commerce:reports:kinds`, `commerce:reports:splits`, `commerce:payouts:exports`.",
 ], [
    "The sales of today on the Overview, the Live view, Reports and Orders are the same number (one test reads all four).",
    "A card is added by a test plugin and can be hidden and moved by a user.",
    "A scheduled report arrives as a file by the store's own mail provider.",
 ]),
 "C10": ("The store runs by its own rules, texts and fields.", [
    "Emails: every email the store sends, per language, with a live preview and a test send, through `MishkaCmsCore.Mail` with `about:` so it shows in the record's story.",
    "Settings as one tabs form of switches, one store at a time, registered on `settings:register`.",
    "Custom fields on products, orders and customers, and record types (reusable records picked on a product); both in the export.",
    "Rules: built-in switches by group and the store's own \"when, if, then\" rules; a rule's \"then\" can be a signal to Mishka Automation.",
    "Events: `commerce:emails:channels`, `commerce:email:before_send`, `commerce:settings:sections`, `commerce:fields:kinds`, `commerce:rules:parts`.",
 ], [
    "An email text changed in one language is what the buyer of that language gets.",
    "A custom field made on Custom fields shows in the product editor, the export and the API.",
    "A rule \"when stock is low, tell the buyer team\" sends one notice through the notification centre.",
 ]),
 "C11": ("Another developer extends the shop without touching it.", [
    "The Extend page over the plugins of mishka_installer: each with its switch per store, its health, what it adds; a plugin's settings form made from its own settings struct.",
    "`MishkaCommerce.Events` with every event name once, a table of all events in the docs, and a contract test per plugin kind in the test kit.",
    "Developers: API keys with scopes, the JSON:API of the resources, webhooks out with their deliveries and \"send again\".",
    "Mishka Automation: trigger events on `automation:trigger_events`, step types on `automation:step_types` (refund an order, change stock, tag a customer, send an email of the store), ready workflows on `automation:templates`.",
    "\"Ask Mishka Automation\" on the pages that have it: a job name per task, a draft as the answer, absent where Automation is not on (#" + str(N['automation']) + ").",
    "A switched-off plugin leaves no part on any page (a test).",
 ], [
    "A test plugin adds a step to the order flow, a filter to Orders, a card to the Overview and a report, and all four go away when it is switched off.",
    "A webhook is delivered, fails, and is sent again from the page.",
    "A workflow of Mishka Automation starts on \"an order is paid\" and runs a step of Commerce.",
 ]),
 "C12": ("An agency runs many stores on one install, and a store can be a paid plan on Mishka Cloud.", [
    "Stores for a master: every store with its state, today's sales and what needs a look; the new-store wizard.",
    "One store: its set-up steps as a checklist that links to the page that holds each, its people, pause and open.",
    "Plan and usage: on Mishka Cloud the plan, its limits as meters and the bill; self-hosted shows no limits. Limits are asked from one module, so no page hard codes them.",
    "Events: `commerce:stores:columns`, `commerce:store:cards`, `commerce:plan:meters`.",
 ], [
    "A master makes a store with the wizard and a store admin of it sees only that store.",
    "A paused store takes no order and says so on its shop pages.",
    "On Cloud, a store at its product limit is told once, where it tries to add the next one.",
 ]),
 "C13": ("The same admin in the hand: every menu page on a narrow screen.", [
    "The bottom bar (Overview, Orders, Products, Customers, More) and the two-level \"More\" sheet from the same menu plugin.",
    "Every table in its card shape, filters as chips, forms as sheets, a wizard as steps; one wide action at the thumb.",
    "The phone-only helpers: scan a barcode to find or count, take a photo into a product, show a code as a QR.",
    "A truly heavy editor (the variant matrix, the page builder, the flow editor) shows its state and its most used actions and links to the big screen.",
    "Event: `commerce:mobile:tabs`.",
 ], [
    "Each page of the phone pictures is reached and used at 390 px wide in a browser test that acts like a person.",
    "No page scrolls sideways; every control is at least 44 px.",
 ]),
 "C14": ("Every kind of record goes in and out, and a shop comes over from another platform.", [
    "One import and export form on every page: rows, format (CSV, Excel, JSON as the API gives it), columns, keep the ids; an import with a dry run that says what would change.",
    "Long runs as AshOban jobs, listed in Activity, with a notice when they end and the file as a download.",
    "Formats and targets as a plugin point, so an ERP connector is a plugin.",
    "Bringing a shop over is the plugin Mishka Migration: products, photos, customers, orders as history, codes, redirects from the old addresses; passwords never come over.",
    "Events: `commerce:io:formats`, `commerce:io:sources`, `commerce:io:before_import`.",
 ], [
    "An export of products imported into an empty store gives the same catalogue.",
    "A dry run changes nothing and says what would change, row by row for the problems.",
    "A test plugin adds a format and it shows on every page's form.",
 ]),
}
for i, (key, what) in enumerate(P.STAGES):
    goal, steps, done = STAGE_BODY[key]
    pg = refs(key)
    need = NEEDS_OF[key]
    need_refs = "nothing" if need == "nothing" else ", ".join(f"#{S[n.strip()]}" for n in need.split(",") if n.strip() in S) or need
    body = (f"Part of #{P.PLAN}. Needs {need_refs}." + (f" Pages: {pg}." if pg else "") + f" What every page shares: #{P.DESIGN}.\n\n## Goal\n{goal}\n\n## Steps\n"
            + "\n".join(f"- [ ] {s}" for s in steps) + "\n\n## Done when\n" + "\n".join(f"- [ ] {d}" for d in done) + "\n")
    (OUT / f"{S[key]:03d}-stage-{key}.md").write_text(f"Stage {key}: {what}\n---\n{body}")

# ---------------------------------------------------------------- needs
needs = {
 "gervaz": ("Needs: what mishka_gervaz must add for this design", f"""Part of #{P.PLAN}, a step of #{S['C0']}.

The admin is built with mishka_gervaz. The design uses it as it is wherever it can; each page issue names its shape (table, form in standard, tabs or wizard mode, custom template). These parts are not in gervaz today. They are useful to every extension, so they go into gervaz itself, each as its own issue there with example code, the workaround used until then and one "Done when". Nothing private is named in that public repo.

## What is asked

- [ ] **Saved views.** A person keeps the filters set now under a name, for themselves or for every admin of the store. Today a view is written in code. Used on Orders, Products, Stock, Customers, Returns, Discounts, Carts, Reports.
- [ ] **Export of the rows.** A table hands the rows the filters show, or the ticked ones, to an export function of the host. Used on every list.
- [ ] **Edit in the row.** A number or a switch is changed in the list and saved by one action (stock, price; the bulk edit grid of Products).
- [ ] **Drag to reorder.** Rows or cards keep an order a person sets (a collection by hand, the order flow).
- [ ] **A lanes template.** The same rows grouped in columns by a field, moved between columns by an action (Fulfilment).
- [ ] **A review step in a wizard.** The last step shows what will be saved.
- [ ] **A read mode of a form.** A record shown with the form's groups and no inputs (detail pages).
- [ ] **Head cards.** A row of numbers above a table from the same query.

## Until then
A custom template or component in Commerce, written so it can be dropped when gervaz has the part.

## Done when
- [ ] Each part has its issue in mishka_gervaz, linked here.
- [ ] Each page issue that waits for a part names it under "Depends on".
"""),
 "core": ("Needs: what Mishka CMS core must add first", f"""Part of #{P.PLAN}, a step of #{S['C0']}.

The core stays a container: it gets at most a mishka_installer event or a part it already has made shareable, and it never names Commerce.

## What is asked

- [ ] **The customize mode of the dashboard as a shared part.** Drag, widths, hide and the card library live in the dashboard page today. The Commerce Overview is made of the same widgets and must arrange them the same way (#{PG['Main']}).
- [ ] **Named roles.** A set of permissions with a name (shop manager, packer, support) that a master gives a CMS user for one site. Today there is only `UserPermission` per user; One store (#62) counts its people by role.
- [ ] **Mail attachments.** An invoice, a credit note and a scheduled report go out as a file. Until then the email carries a signed link.
- [ ] **A notice with a download.** Confirm that `metadata: %{{"download" => true}}` covers an export file of any size.
- [ ] **The cookie notice says "agreed".** A way for an extension to ask whether a visitor agreed, so a tag of another company fires only then (#{PG['Kit']}).

## Reused as they are
Activity, `Notify.deliver/2`, `Mail`, permissions and the page guard, the store switch for a master, `topbar:search`, `topbar:needs`, `settings:register`, language editions, the page builder and the kit upgrade.

## Done when
- [ ] Each need has its issue in the core repo, linked here, or a note here why it is not needed.
"""),
 "pay": ("Needs: what the payment SDK must add for a shop", f"""Part of #{P.PLAN}, a step of #{S['C0']} and #{S['C2']}.

Payments go only through mishka_pay. It already gives the checkout, payment intents, capture, refunds, webhooks with an inbox, keys per store, the platform fee, the provider's tax service, invoices and credit notes, payouts, test mode and risk signals.

## What is asked

- [ ] **Payment not by card**: cash on delivery, bank transfer, pay at pickup, as a provider plugin, so an order can be "awaiting payment" and be marked paid by a person. (Owner question 4 of #{P.PLAN}: here or inside Commerce.)
- [ ] **A fuller second provider**: capture, disputes and customers, so a store is not tied to one provider.
- [ ] **Wallet domain registration** for a store's own domain.
- [ ] **Store credit** is kept by Commerce, not at the provider, so it works with every provider.

## Done when
- [ ] Each need has its issue in mishka_pay (no private name in that public repo), linked here.
- [ ] #{S['C2']} names what it can ship before each one lands.
"""),
 "automation": ("Needs: what Mishka Automation gives and must add", f"""Part of #{P.PLAN}, a step of #{S['C0']} and #{S['C11']}.

Commerce has no AI and no workflow engine of its own. Mishka Automation is an optional dependency: Commerce compiles and runs without it, and where it is not on for a store, nothing of it shows.

## What exists and is used
- Trigger events on `automation:trigger_events`, announced with `MishkaAutomation.Triggers.heard/3` (an order is placed, paid, at a step; a cart is left; stock is low; a return is asked for).
- Step types on `automation:step_types` (refund an order, change stock, tag a customer, send an email of the store).
- `MishkaAutomation.signal/4` from a rule of the store, and ready workflows on `automation:templates`.
- A plugin step of the order flow is Commerce's own installer event; each step can start workflows.

## What is asked
- [ ] **"Ask a model" for an extension**: one call with a job name (`commerce.product_text`, `commerce.order_reply`, `commerce.segment_from_words`, `commerce.report_answer`), the values, the actor and the store; the answer is a draft. The store picks the model for a job in Automation's settings; Commerce never names a model.
- [ ] **One function that says whether Automation can be used for a store**, so the "Ask Automation" button shows or hides.

## The rule on every page
A person always accepts the draft; Commerce never lets a model change a record by itself. The run is in Activity and the notice comes from the notification centre.

## Done when
- [ ] The two asks are linked to their issues in mishka_automation.
- [ ] The job names of Commerce are listed in one module and in the docs.
"""),
}
for k, (title, body) in needs.items():
    (OUT / f"{N[k]:03d}-needs-{k}.md").write_text(f"{title}\n---\n{body}")
print(sorted(p.name for p in OUT.iterdir()))
