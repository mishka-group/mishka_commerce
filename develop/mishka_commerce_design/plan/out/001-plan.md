Plan: Mishka Commerce, a shop inside Mishka CMS: one install, many stores, each with its own payments
---
> A shop that lives inside Mishka CMS: one install, many stores, each store with its own payments. It is a Mishka CMS extension built on mishka_installer, mishka_gervaz, mishka_pay and, where a store has it, Mishka Automation. The research is in #2. What every page shares (menu, how pages connect, live updates, forms, the phone) is in #3. Every page has its own issue with the pictures of its design.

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
| Overview | #23 | C9 (#13) | Commerce > Overview |
| Live view | #24 | C9 (#13) | Overview > Live view |
| Reports | #25 | C9 (#13) | Overview > Reports |
| Orders | #26 | C5 (#9) | Commerce > Orders |
| One order | #27 | C5 (#9) | opens from Orders |
| Order flow | #28 | C5 (#9) | Extend > Order flow |
| Products | #29 | C1 (#5) | Commerce > Products |
| One product | #30 | C1 (#5) | opens from Products |
| Product editor | #31 | C1 (#5) | opens from Products and One product |
| Collections | #32 | C1 (#5) | Products > Collections |
| One collection | #33 | C1 (#5) | opens from Collections |
| Stock | #34 | C1 (#5) | Products > Stock |
| Payments | #35 | C2 (#6) | Commerce > Payments |
| One provider | #36 | C2 (#6) | opens from Payments |
| Tax | #37 | C2 (#6) | Payments > Tax |
| Storefront | #38 | C3 (#7) | Commerce > Storefront |
| Languages and currencies | #39 | C3 (#7) | Storefront > Languages and currencies |
| Abandoned carts | #40 | C4 (#8) | Orders > Abandoned carts |
| One cart | #41 | C4 (#8) | opens from Abandoned carts |
| Shipping | #42 | C6 (#10) | Commerce > Shipping |
| One shipping zone | #43 | C6 (#10) | opens from Shipping |
| Fulfilment | #44 | C6 (#10) | Orders > Fulfilment |
| One shipment | #45 | C6 (#10) | opens from Fulfilment |
| Returns | #46 | C7 (#11) | Orders > Returns |
| One return | #47 | C7 (#11) | opens from Returns |
| Customers | #48 | C8 (#12) | Commerce > Customers |
| One customer | #49 | C8 (#12) | opens from Customers |
| Segments | #50 | C8 (#12) | Customers > Segments |
| Discounts | #51 | C8 (#12) | Commerce > Discounts |
| One discount | #52 | C8 (#12) | opens from Discounts |
| Payouts | #53 | C9 (#13) | Payments > Payouts |
| Emails | #54 | C10 (#14) | Storefront > Emails |
| Settings | #55 | C10 (#14) | Commerce > Settings |
| Custom fields | #56 | C10 (#14) | Extend > Custom fields |
| Rules | #57 | C10 (#14) | Extend > Rules |
| Extend | #58 | C11 (#15) | Commerce > Extend |
| One plugin | #59 | C11 (#15) | opens from Extend |
| Developers | #60 | C11 (#15) | Extend > Developers |
| Stores | #61 | C12 (#16) | Settings > Stores |
| One store | #62 | C12 (#16) | opens from Stores |
| Plan and usage | #63 | C12 (#16) | Settings > Plan and usage |
| On a phone: the day | #64 | C13 (#17) | the same menu, narrow |
| On a phone: selling | #65 | C13 (#17) | the same menu, narrow |
| On a phone: catalogue | #66 | C13 (#17) | the same menu, narrow |
| On a phone: buyers and offers | #67 | C13 (#17) | the same menu, narrow |
| On a phone: set-up | #68 | C13 (#17) | the same menu, narrow |
| On a phone: extend and stores | #69 | C13 (#17) | the same menu, narrow |

What all pages share is #3. A page issue is the single source of truth for that page and wins over the design.

## Stages and order of work

| Order | Stage | Issue | Needs | Pages |
|---|---|---|---|---|
| 1 | C0: the skeleton: an empty but real extension, and every need of the CMS, gervaz, the payment SDK and Automation filed where it belongs | #4 | nothing | none of its own |
| 2 | C1: the catalogue (products, variants, bundles, collections, stock) | #5 | C0 | #29, #30, #31, #32, #33, #34 |
| 3 | C2: getting paid: providers per store, test mode, tax by the provider | #6 | C0 | #35, #36, #37 |
| 4 | C3: the storefront (kit components, shop pages, search, feeds, policies, languages) | #7 | C1 | #38, #39 |
| 5 | C4: cart and checkout (cart, checkout, left carts and reminders) | #8 | C1, C2, C3 | #40, #41 |
| 6 | C5: orders (the list, one order, the open order flow) | #9 | C4 | #26, #27, #28 |
| 7 | C6: delivery (zones and rates, pickup, fulfilment, shipments) | #10 | C5 | #42, #43, #44, #45 |
| 8 | C7: returns and refunds | #11 | C5, C6 | #46, #47 |
| 9 | C8: buyers and offers (customers, segments, discounts, store credit, privacy) | #12 | C4, C5 | #48, #49, #50, #51, #52 |
| 10 | C9: numbers and money out (Overview, Live view, Reports, payouts) | #13 | C5, C2 | #23, #24, #25, #53 |
| 11 | C10: running the store (emails, settings, custom fields, rules) | #14 | C5 | #54, #55, #56, #57 |
| 12 | C11: extend (plugins, developers, Mishka Automation) | #15 | C5 | #58, #59, #60 |
| 13 | C12: many stores and Mishka Cloud (stores, one store, plan and usage) | #16 | C2 | #61, #62, #63 |
| 14 | C13: the phone | #17 | the pages it shows | #64, #65, #66, #67, #68, #69 |
| 15 | C14: import, export and bringing a shop over | #18 | C1, C5, C8 | none of its own |

Work goes one small testable step at a time. A page that belongs to a stage shows only the parts that stage has built; a later stage adds its part to an earlier page and says so in its steps. A stage is done when its "Done when" list is proven and its page issues are closed.

## What others must add first

| Need | Today | Where |
|---|---|---|
| Saved views, export of the rows, edit in the row, drag to reorder, a lanes template, a review step in a wizard, a read mode, head cards above a table | not in mishka_gervaz; a view is written in code, a detail page and lanes are custom templates | #19 (issues go to mishka_gervaz, so every extension gets them) |
| The customize mode of the dashboard (drag, hide, card library) as a part another page can use; mail attachments | the mode lives in the dashboard page itself; the mailer sends no attachment | #20 (issues go to mishka_cms_core; the core stays a container) |
| Payment not by card: cash on delivery, bank transfer, pay at pickup; a fuller second provider | the SDK has two providers, one of them small, and no offline payment | #21 |
| "Ask a model" for an extension, with a job name and a draft as the answer | planned in Mishka Automation, not built; triggers, steps and signals exist | #22 |

Nothing in the core, the host or another package names Commerce. Removing the package removes everything.

## Rules that hold for every stage

- **Use the CMS.** Logs are Activity (AshEvents with the extension's event log, or an `activity:sources` source). Notices go through `MishkaCmsCore.Notify.deliver/2`. Emails go through `MishkaCmsCore.Mail`, each store through its own mail provider. People and permissions are the CMS's; a page gate is `admin:dashboard:commerce:<area>`. The Overview cards are `MishkaCmsCore.Dashboard.Widget` widgets. Search is `topbar:search`, the bell is `topbar:needs`. Commerce builds none of these again.
- **Every row belongs to one store.** Attribute multitenancy on a private `site_id`, given by one policy fragment per permission area. A master reads All stores through `:master_read` and changes one store; every form works for a master (with a store choice) and for a store admin.
- **Plugin points, not hard code.** Wherever a shop may want other logic, Commerce fires a mishka_installer event: `before_<verb>` when the answer is read, a past tense when it is a notice. All names are written once in `MishkaCommerce.Events`. A point that cannot run, raises or runs out of time refuses the action; a failing plugin is never the same as no plugin.
- **mishka_gervaz for every table, form and page that is shown.** Tables by streams, reads async, page by page. A wizard, a tabs form or a standard form before a custom one; a custom template only for what gervaz cannot draw, and what many extensions would need goes into gervaz (#19). Each page issue names its shape.
- **Payments only through mishka_pay.** Keys per store, sealed, with a test and a live set. Tax is the provider's tax service. Money is an integer in minor units with its currency.
- **AI only through Mishka Automation.** Commerce names a job ("write the product text"), Automation runs it and hands back a draft a person accepts. Automation is an optional dependency: without it, nothing of it shows (#22).
- **Open order flow.** The steps of an order are a list a plugin can add to, and each step can start Automation workflows (#28).
- **Import and export on every page**, in the shapes of the API, with formats and targets as a plugin point (#18).
- **Public pages are kit components plus installer-made CMS pages**, never a public LiveView. Public routes are for actions only.
- **Ash and its ecosystem to the maximum, before any code of our own.** Data, rules and work are Ash resources, actions, policies, calculations, aggregates and notifiers; jobs are AshOban; the log is AshEvents; the API is the Ash JSON:API layer the CMS already ships. Something is written by hand only when nothing in Ash or its family does it, and the issue says why. Migrations only from `mix ash.codegen`.
- **Every part is a mishka_installer plugin**, as in the other Mishka systems: each area of Commerce registers through mishka_installer, can be switched off, and is extended through its events.
- **guarded_struct instead of a plain struct, everywhere**: every resource input, every embedded or structured value, every options map and every struct Commerce makes is a guarded_struct with its validation and sanitising. No bare `defstruct`.
- `Phoenix.LiveView.JS` before a JS hook, no `rescue` on a hot path, count the queries a change adds.
- **Tests against the real thing**: the provider's sandbox for payments, no sleeps, the truth test once before a payment stage is called done. Locally only touched tests; the full run on GitHub CI.
- **No backward compatibility** code: first release, fresh installs.
- **Licence: Apache-2.0 with REUSE** (owner, 2026-12-02), set up when coding starts (#4). No licence screens in the admin.
- **Version 0.0.1.** Every issue of this plan is in the milestone 0.0.1. No Elixir project is started yet: this repo holds the plan until the owner says to start.
- **Before coding starts** the agent structure and rules of Mishka Automation come here first (`AGENTS.md`, `FRICTION.md`, the glossary, the rule files, the skills), fitted to Commerce (#4). Not now.

## Open with the owner

1. **Plan values on Mishka Cloud.** The design shows samples: Free at 0 with 10 products, Hosted store at 79 a month, a fee of 1% of the payments Cloud moves and none on cash or bank transfer. They are placeholders.
2. **The Storefront page.** The page builder already edits the shop pages. The design keeps one Storefront page for the shop blocks, search, feeds and policies; say if it should shrink to a list of links.
3. **Where offline payment lives**: a provider plugin of mishka_pay (my choice, so every extension gets it) or inside Commerce (#21).
4. **The phone** is the same admin on a narrow screen (gervaz tables as cards, forms as sheets), not a native app.
5. **Labels and milestones.** The labels are `plan`, `stage`, `page`, `design`, `research` and `needs`; every issue is in the milestone 0.0.1.
6. **The first release.** The business review says: sell catalogue, cart to order, fulfilment, storefront, admin, discounts, shipping, delegated tax, stock and API first. That is stages C0 to C8; C9 to C14 can follow in any order after C5.
