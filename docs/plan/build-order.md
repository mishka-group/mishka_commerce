# Mishka Commerce: build order

Who builds what, in which wave, and which files each lane owns. It follows
[architecture.md](architecture.md): read that first. Stages C0 to C14 and every page (#23 to #69) are
covered; the table at the end maps each issue to its lane.

Status: the plan to build from. Written 2026-12-21.

## Rules for every lane

**At most four builders at a time** (8 cores, 34 GB). A wave's lanes run together; a wave starts
when the lanes it needs are merged.

**Git.**
- Commerce work is committed and pushed straight to `master` of this repo: no feature branch, no
  PR. One commit per task, `type(scope): what the code now does`.
- A lane may work in a worktree (`mishka_commerce_<lane>`), with its own port (4031 to 4034), its own
  database name and its own `MIX_TEST_PARTITION`. It ends when its work is rebased on `master`,
  proven there, pushed, and the worktree removed. Nothing stays uncommitted or on a side branch.
- A fix in any other repo goes on **one branch per repo**, named `feat/commerce-needs`, pushed, with
  one PR that only the owner merges. Lanes that touch the same upstream repo share that branch, so
  they run one after another or own separate files (said per lane below).
- Since an upstream PR may stay open, each lane says which upstream branch it needs checked out in
  the CMS's `__extensions/`, and what Commerce does against the released Hex version until then.
  Commerce must compile and pass `mix ci` against Hex at every commit: a call into an unreleased
  function is guarded (`function_exported?/3` or a capability the package answers), never assumed.
- Never touch the owner's port 4040 or the database `mishka_cms_dev`.

**No shared file is edited by two lanes of one wave.** Lane 1.1 writes the shared files once, and
they only fold what each area gives:

| Shared file | How a lane adds to it without editing it |
|---|---|
| the domain (`lib/mishka_commerce.ex`) | the area's Spark fragment `MishkaCommerce.<Area>.Domain` (resources, code interface, JSON:API routes) |
| `Application.plugins/0`, `Routes`, `SidebarMenu`, the settings hook, `Topics`, the seed | the area's `Area` module: `plugins/0`, `routes/1`, `menu/0`, `settings/0`, `topics/0`, `samples/0` |
| a record page another area adds to | a page part in `lib/mishka_commerce_web/parts/<area>/` |
| `MishkaCommerce.Events` | complete after 1.1 (every name of #3 and of the page issues). A new name is one line in the lane's own area block of the file |
| `MishkaCommerceWeb.Components`, `Design` | owned by lane 1.2. A lane that needs a new shared piece keeps it in `parts/<area>/` and names it in its handoff; lane 10.4 promotes what two areas use |
| `mix.exs`, `mix.lock` | lane 1.1 adds every dependency the plan needs. Later only a lane that says so |
| `priv/cms_ui_kits/mishka_commerce.json` | built from `priv/kit_src/`; a lane owns its component folders and rebuilds the file as the last step before its push |
| `GLOSSARY.md`, `FRICTION.md`, `TODO.md`, `docs/INDEX.md`, `CHANGELOG.md` | append at the end of the right section; rebase before push |

**Every lane, before it says done.**
1. Load `.claude/skills/mishka-code-design/` and the reference for its area. Read the page issues it
   owns whole, and each board in the design in every state of the design bar (self-hosted and Cloud,
   master and store admin, slots shown and hidden), in the three sample stores.
2. Tests the way `docs/agents/testing.md` says: the tenant test covers every new resource from its
   first commit; each plugin point has its contract case; `async: true`; no sleep; `mix test
   --slowest 10` in the report; touched tests while working, `mix ci` once before the push.
3. Each new `before_` question has two tests: a plugin refuses, and a plugin that raises also refuses.
4. `mix ash.codegen <name>` after a resource change; never a hand-written migration.
5. Every table and every form is mishka_gervaz's, drawn with a piece of lane 1.2; the no-hand-markup
   test is green. A page that needs a piece that does not exist adds it to `templates/`,
   `form_templates/` or `field_types/` as its own file, never as markup in the page. Every
   placeholder is a `# TODO:` and a line in `TODO.md`; a lane ends with none of its own.
6. **The browser walk** on the CMS at `http://localhost:4030`, next to the design at
   `http://localhost:4388`, by a tester who is not the builder, in the owner's Chrome, as four
   people: a **seller** (a store admin of one store), a **tenant admin** (a site user with only the
   area's permission, and one with none: the page must refuse), a **master** (All stores and one store
   picked), and a **buyer** (a guest and a signed-in buyer on the shop pages). Bad input, reload, two
   tabs, 390 px wide, the empty state. Console and server log read. The walk below each lane is what
   must pass.
7. **Compare with the design**: the page beside its board, element by element, in each real state.
   The dark "DESIGN VIEW" bar and the "Boards" button are tools of the design and are not built:
   hosting comes from the real install, the role from the signed-in user, the slots from the
   installed plugins.
8. A handoff in `docs/handoffs/`, and no `open` row of its own in `FRICTION.md`.

## Waves at a glance

| Wave | Lanes (at most four at once) |
|---|---|
| 1 | 1.1 skeleton (alone), then 1.2 the gervaz adapter, templates, form templates and field types (with the test that fails on hand-written tables, forms and inputs), 1.3 test kit and sample world, 1.4 core: visitor key and shared customize, 1.5 mishka_pay: offline provider and shop needs |
| 2 | 2.1 catalogue data, 2.2 getting paid, 2.3 buyers, 2.4 settings and languages |
| 3 | 3.1 products, 3.2 product editor, 3.3 collections, 3.4 stock |
| 4 | 4.1 shipping, 4.2 discounts and segments, 4.3 storefront, 4.4 orders data and order flow |
| 5 | 5.1 cart and checkout, 5.2 orders pages, 5.3 emails, 5.4 numbers base and overview |
| 6 | 6.1 fulfilment and shipments, 6.2 returns and refunds, 6.3 abandoned carts, 6.4 buyer account and privacy |
| 7 | 7.1 live view, reports and payouts, 7.2 custom fields and rules, 7.3 extend and developers, 7.4 stores and plan |
| 8 | 8.1 import and export, 8.2 the phone, 8.3 product kinds wired end to end, 8.4 host and core: API needs |
| 9 | 9.1 Automation: triggers, steps, templates, 9.2 Automation: MCP hub tools, agent actions, knowledge, 9.3 Automation: AI jobs and Ask Automation, 9.4 digital goods adapter (separate repo) |
| 10 | 10.1 security, 10.2 queries and concurrency, 10.3 accessibility, phone width, right to left, design sweep, 10.4 upstream the generic parts, plugin author docs, truth tests |

## Wave 1: the skeleton and the shared foundations

### 1.1 Skeleton (runs alone, first)
- **Goal:** an empty but real extension, and every shared file in its final shape. Issue #4.
- **Owns:** `mix.exs` (adds `ash_state_machine`, `ash_events`, `ash_json_api`, `mishka_pay`,
  `usage_rules`; queues in `application/0`), `lib/mishka_commerce.ex`, `application.ex`, `areas.ex`,
  `events.ex` (every name), `plugin_run.ex`, `plugins.ex`, `plugin/` (the contract base and
  `MishkaCommerce.Slot`), `permissions.ex`, `provision.ex`, `topics.ex`, `money.ex`, `event_log.ex`,
  `settings.ex`, `limits.ex` (self-hosted answers only), `resources/__fragments/` (the 17 policy
  fragments), `hooks/` (settings, seed skeleton, doctor, sidebar status), an empty `area.ex` and
  `domain.ex` for every area, `store/store_profile.ex`, `lib/mishka_commerce_web/routes.ex`,
  `sidebar_menu.ex`, the Overview page (empty state only) and the Settings page shell with the
  "Store details" section, `lib/mishka_commerce/test/` (`Test`, `TenantCase`), `test/support/`.
- **Needs:** nothing. Compiles against Hex.
- **Tests:** tenant test on `StoreProfile`; the authorizer task; the schema test; `PluginRun.ask/4`
  refuses on refuse, raise, exit, time-out and cannot-run; `tell/3` never fails its caller; a store's
  switch hides a plugin; `Money` rounding and `allocate/2` (property test); install twice changes
  nothing; no `:live` in `routes(:public)`.
- **Done when:** the host compiles with the extension; `mix ci` is green; the `FRICTION.md` row on
  places and `PageParts` is closed by ADR 0001.
- **Walk:** master and store admin see "Commerce" in the menu and an empty Overview; a site user
  with no commerce permission does not; Settings saves the store's legal name for one store, and a
  master on All stores is asked which store.

### 1.2 The gervaz adapter, templates, form templates and field types
- **Goal:** every table and every form of the admin is mishka_gervaz's, so the adapter and every
  shared template exist before the first page. Architecture section 11, whole. Issues #3, #19
  ("until then").
- **Owns:** `lib/mishka_commerce_web/ui_adapter.ex` and `ui_adapter/`; `templates/` (Rows, MiniRows,
  Gallery and the card chrome, Lanes, GroupedList, Stream, EditGrid, StepCards, Tracking, the column
  and action types); `form_templates/` (Split, Cards, Read, Confirm); `field_types/` (Money, RuleRows,
  ChoiceCards, Countries, StructFields, Review; the others arrive with the lane that needs them, in
  this folder, one file each); `components.ex`, `design.ex`, `slots.ex`; `shared/` (SavedViews,
  IoButton and the IoForm shell, AskButton, LiveSwitch, StorePick); `thumb_bar.ex`;
  `store/saved_view.ex`; `__helpers/store_field.ex`, `form_store.ex`;
  `test/mishka_commerce_web/no_hand_markup_test.exs` and the routes check beside it.
- **Reads first:** `mishka_automation/lib/mishka_automation_web/ui_adapter.ex`, its `templates/` and
  `field_types/`; `mishka_blog/lib/mishka_blog_web/templates/`; `mishka_document/lib/mishka_document_web/templates/`;
  the core's `MishkaCmsCoreWeb.TableTemplate` and `Templates.CardChrome`; gervaz's
  `table/behaviours/template.ex`, `form/behaviours/template.ex`, `form/behaviours/field_type.ex`,
  `form/templates/standard.ex`.
- **Needs:** 1.1. Hex gervaz and core. If the builder is one person short of time, the lane splits
  in two that own different folders: tables (`templates/`) and forms (`form_templates/`,
  `field_types/`, the adapter).
- **Tests:** **the test that fails on a hand-written table, form or input in `lib/`** (section 11),
  proven red by a planted `<input>` and a planted `<table>`; the routes check; each template renders
  rows, empty, loading, error and the narrow shape from a test resource on `Ash.DataLayer.Simple`;
  each field type's `parse_params/2`, `validate/2` and `sanitize/2`; SavedView tenant and its "mine or
  store" scope; StoreField for a master on All stores, a master with a store, a store admin; a place
  with no part draws nothing.
- **Done when:** a dev-only page (not in the menu, compiled only in `:dev` and `:test`) shows every
  template, form template and field type on sample rows next to the design's chrome, in light and
  dark, at 390 px, and every later lane finds the piece its page needs already there.
- **Walk:** that page as master and store admin; a saved view kept, reloaded, shared with the store,
  deleted; a drawer with a changed form asks before closing; the edit grid saves a cell.

### 1.3 Test kit and sample world
- **Goal:** the kit of architecture section 15 and the seed that makes the design's three stores.
- **Owns:** `lib/mishka_commerce/test/` (`World`, `Assertions`, `Factory`, the contract case base,
  the stand-ins), `hooks/seed.ex`, `lib/mishka_commerce/dev/` (the sample data read from
  `develop/mishka_commerce_design/kit2/data/`, as plain data files), `docs/agents/testing.md` update.
- **Needs:** 1.1. Starts once `Test` and `TenantCase` exist; the two lanes own different files of
  `test/`.
- **Tests:** the kit tests itself (`World` pipes, `story/1`); the seed part `samples` is refused in a
  production build; the seed twice makes nothing twice.
- **Done when:** `mix dev_reset` on the host gives three stores with their profiles, and each later
  lane only adds `<Area>.Samples`.
- **Walk:** master sees three stores in the switch; each store admin signs in and sees only its own.

### 1.4 Core: the visitor key and the shared customize mode (repo `mishka_cms_core`)
- **Goal:** two generic parts, naming nothing of Commerce.
  (a) A **visitor key**: a random value kept in the visitor's session by the browser pipeline,
  assigned in the public page's LiveView and handed to `PageSource.given/2` and to a component that
  declares the attribute. (b) The dashboard's **customize mode** (drag, widths, hide, card library)
  as a part another page can mount with its own layout key (today the key is fixed,
  `lib/mishka_cms_core/dashboard/widget.ex:1007`).
- **Branch:** `feat/commerce-needs` in `mishka_cms_core`, one PR. Owns only the files of these two
  parts and their tests.
- **Deferrable?** (a) No: the guest cart needs it. (b) No for #23's arrange and hide.
- **Against Hex until merged:** a guest's "Add to cart" opens sign-in ("Sign in to buy"), and a
  signed-in buyer's cart works; the Overview shows its cards in the built-in order with no
  "Customize" button. Nothing dead shows.
- **Tests (in core):** the key is stable across pages of one session, differs between visitors, is
  never in markup; a second page mounts the customize part with its own key.
- **Walk:** on the CMS dashboard at `http://localhost:4030`, customize still works as before.

### 1.5 mishka_pay: offline payment and what a shop needs (repo `mishka_pay`, public: name nothing private)
- **Goal:** (a) a provider plugin for payment not by card (cash on delivery, bank transfer, pay at
  pickup): a checkout that needs no key, a payment that waits and is marked paid or refunded by a
  person. (b) A provider says which credential fields it needs and their labels, so a host can draw
  its form. (c) The tenant joins the inbox identity. (d) Optional: `mishka_pay:refund:changed` and
  `mishka_pay:payout:changed`. Issue #21.
- **Branch:** `feat/commerce-needs` in `mishka_pay`, one PR. Read `.claude/skills/mishka-pay-provider/`
  there first; the provider passes `MishkaPay.ProviderCase`.
- **Deferrable?** (a) Yes without a dead part: until released no offline way is listed. (b) Yes:
  generic labels. (c) No for two packages on one provider account; harmless for one. (d) Yes.
- **Not asked:** wallet domain registration and a fuller second provider (#21) are left for later;
  no page of the design needs them, and the pages say "not with this provider" where PayPal lacks a
  part.
- **Walk:** none of its own; proven in lane 2.2.

## Wave 2: data the rest stands on

### 2.1 Catalogue data
- **Goal:** the catalogue resources and their rules. Issue #5 (data).
- **Owns:** `lib/mishka_commerce/catalogue/` except `collection*.ex`; `plugin/product_kind.ex`;
  `catalogue/samples.ex`.
- **Needs:** 1.1, 1.3.
- **Tests:** tenant; a product with three options makes its variants; SKU unique per store;
  `before_publish` refuses, and a raising plugin refuses; a set's "to sell" follows its parts (with a
  stand-in stock read until 3.4); one state per language; `ProductKindCase` on the Voucher stand-in.
- **Done when:** the sample world has its products through the real actions.
- **Walk:** none (no page); a `World` story in the handoff.

### 2.2 Getting paid (C2)
- **Goal:** keys per store, the webhook, the inbox, Payments, One provider, Tax. Issues #6, #35,
  #36, #37.
- **Owns:** `lib/mishka_commerce/pay/`, `lib/mishka_commerce_web/controllers/webhook_controller.ex`,
  `live/admin/dashboard/payments/`, `provider/`, `tax/`, `templates/provider_card.ex`.
- **Needs:** 1.1, 1.2. Upstream: `mishka_pay` on `feat/commerce-needs` for offline ways and field
  labels; against Hex 0.0.4 the page lists Stripe and PayPal, generic labels, no offline way.
- **Tests:** the keys of one store never answer for another tenant (and never for a tenant that does
  not start with `commerce:`); a wrong signature is refused and listed; an event twice is one inbox
  row; a replay handles a missed event once; a foreign tenant's event is ignored with telemetry; tax
  off states with PayPal only. Through `MishkaPay.Test` stubs, no network.
- **Done when:** the truth test: a sandbox account connected, a test payment through and shown.
- **Walk:** seller connects test keys, sees the health, runs a test payment, switches to live and is
  asked to confirm; a user without `payment` is refused; master sees providers of all stores with a
  store column and can change one store's; keys are never shown again after save.

### 2.3 Buyers
- **Goal:** customers, addresses, consent, notes, store credit, and their pages. Issues #12 (part),
  #48, #49.
- **Owns:** `lib/mishka_commerce/buyers/` except `segment*.ex` and `privacy_request.ex`;
  `live/admin/dashboard/customers/`, `customer/`; `parts/buyers/`.
- **Needs:** 1.1, 1.2.
- **Tests:** tenant; one customer per email per store; merge moves what the issue says, asks
  `before_merge`, is final; the credit ledger never goes below zero under two spends at once; a
  buyer's rows are read only by that buyer through the `:my_*` actions.
- **Done when:** Customers and One customer match their boards for what exists; orders, returns and
  carts blocks arrive as parts from their lanes, and until then those places draw nothing.
- **Walk:** seller adds a customer, tags, notes, gives credit by hand (final, reason asked), merges
  two; a user with only `order` cannot open Customers; master sees the store column.

### 2.4 Settings, languages and currencies
- **Goal:** the Settings page whole, and Languages and currencies. Issues #14 (settings), #55, #39.
- **Owns:** `live/admin/dashboard/settings/`, `languages/`, `parts/store/`, `store/area.ex`
  (settings keys of the store), `store/__helpers/rates.ex`.
- **Needs:** 1.1, 1.2.
- **Tests:** a setting of one store is not another's; each key's limits; a shown currency converts
  with the typed rate; `commerce:settings:sections` adds and removes a section with a test plugin.
- **Done when:** every card of #55 that belongs to a built area works; a card of a later area is
  that area's section part and appears with it.
- **Walk:** seller flips switches and reloads; master picks "Settings for" a store on All stores;
  a right-to-left store shows its own texts right to left.

## Wave 3: the catalogue's pages and stock

### 3.1 Products and One product
- **Issues:** #29, #30. **Owns:** `live/admin/dashboard/products/`, `product/`,
  `templates/product_card.ex`, `catalogue/__fragments/product_admin.ex` (the gervaz table),
  `parts/catalogue/`.
- **Needs:** 2.1, 1.2. Stock numbers come from `Stock` code interface; before 3.4 merges they read
  zero through the interface's own function, and 3.4 lands in the same wave.
- **Tests:** tabs and tiles in one grouped read (query count); bulk actions; table and gallery
  switch; the edit grid saves a price; export of the rows shown; places take a test plugin's column,
  filter and action.
- **Walk:** seller filters, saves a view, edits prices in the grid, hides and publishes in bulk,
  opens a product, duplicates it; empty store shows the one action that fills it.

### 3.2 Product editor
- **Issues:** #31. **Owns:** `live/admin/dashboard/product_edit/`, `field_types/variant_matrix.ex`,
  `field_types/kind_fields.ex`, `catalogue/__fragments/product_form.ex`.
- **Needs:** 2.1, 1.2. **Tests:** the wizard saves a draft at each step and survives a reload; three
  options make the matrix; removing a variant with held units is refused; the plan cap is asked from
  `Limits`; a product kind's section shows for that kind only; leaving a changed form asks.
- **Walk:** seller makes a product with three options in the wizard, uploads photos, translates it,
  publishes; edits it in tabs; bad price and duplicate SKU give plain errors.

### 3.3 Collections
- **Issues:** #32, #33. **Owns:** `catalogue/collection.ex`, `collection_rule.ex`,
  `collection_item.ex`, `plugin/collection_rule.ex`, `live/admin/dashboard/collections/`,
  `collection/`, `templates/collection_card.ex`.
- **Needs:** 2.1. **Tests:** a rule collection is computed live and never by SQL text; a hand
  collection keeps its order (move buttons, and drag where the piece allows); a plugin's rule kind.
- **Walk:** seller makes one by hand and one by rule, reorders, puts one in the menu, hides one.

### 3.4 Stock
- **Issues:** #34, #5 (stock rules). **Owns:** `lib/mishka_commerce/stock/`,
  `live/admin/dashboard/stock/`, `parts/stock/`.
- **Needs:** 2.1. **Tests:** every change is a `StockMove`; a move between places keeps the total; a
  count corrects the shelf; a batch received tells waiting buyers once; **two processes cannot both
  hold the last unit**; an expired hold gives the unit back; `ran_low` fires once per crossing.
- **Walk:** seller receives a batch, moves stock, counts a shelf, edits a number in the row, sets
  "low from"; a user with only `catalogue` sees stock but cannot change it.

## Wave 4: what a sale needs

### 4.1 Shipping
- **Issues:** #10 (zones, rates, carriers, pickup), #42, #43. **Owns:**
  `delivery/shipping_zone.ex`, `shipping_rate.ex`, `carrier.ex`, `pickup_point.ex`,
  `delivery/rates.ex` (`Delivery.Rates.quote/2`), `plugin/rate.ex`, `plugin/carrier.ex`,
  `live/admin/dashboard/shipping/`, `zone/`, `templates/zone_card.ex`, `field_types/rate_settings.ex`.
- **Needs:** 1.2, 2.4. **Tests:** a zone with three rates prices a light, a heavy and a large cart;
  a country in two live zones is refused; a test carrier adds live rates through
  `commerce:shipping:rates`; local delivery by postcode; "Try a cart".
- **Walk:** seller makes a zone, three rates, a pickup place, local delivery; pauses a zone.

### 4.2 Discounts and segments
- **Issues:** #12 (offers, segments), #50, #51, #52. **Owns:** `lib/mishka_commerce/offers/`,
  `buyers/segment.ex`, `segment_member.ex`, `plugin/discount_kind.ex`, `plugin/segment_field.ex`,
  `live/admin/dashboard/discounts/`, `discount/`, `segments/`.
- **Needs:** 2.3. **Tests:** `Offers.Apply.apply/2` for each kind and for what stacks; 500 single-use
  codes made, exported, each works once under two uses at once; a segment's conditions compile to a
  filter and count right; a discount for a segment works only for its buyers.
- **Walk:** seller makes a code, an automatic offer, a batch of codes, a segment "bought twice,
  nothing since 60 days" and sees its live count.

### 4.3 Storefront
- **Issues:** #7, #38. **Owns:** `lib/mishka_commerce/storefront/`, `priv/kit_src/` for the Browse,
  Product and Store groups, the kit build task, the installer pages in `storefront/pages.ex` (read by
  `Provision`), `controllers/feed_controller.ex`, `live/admin/dashboard/storefront/`,
  `plugin/feed.ex`, `search_source.ex`, `tag.ex`, `policy_page.ex`.
- **Needs:** 2.1, 3.4 for the stock note (it lands in wave 3). Hex core is enough for browsing.
- **Tests:** a fresh store has its shop, product and collection pages after install, in two languages
  and one right-to-left; a moved page is still found by its record; an edited page survives a kit
  upgrade; a draft product is not readable by a visitor (policy test, not a hidden button); search
  words that found nothing are counted; no public LiveView.
- **Walk:** buyer (guest) browses the shop, a collection, a product, searches, filters, switches
  language; seller edits the shop page in the page builder and the link still works.

### 4.4 Orders data and the order flow
- **Issues:** #9 (data, flow), #28. **Owns:** `lib/mishka_commerce/orders/` (resources, the place
  action, the flow engine, signals), `plugin/flow_step_kind.ex`, `live/admin/dashboard/flow/`.
- **Needs:** 2.1, 2.3, 3.4. Places from a `Carts.Snapshot`; until 5.1 the snapshot is built by the
  test kit.
- **Tests:** the place action is one order for one cart under two callers at once; numbers are
  per store and never reused; a step moves only along the store's rows; a test plugin adds a step and
  `before_step` refuses; a test order holds nothing and moves no number; every move writes an
  `OrderEvent`.
- **Walk:** seller renames a step, adds a store step, sets who and a target time, reorders, and sees
  the waiting counts (zero until orders exist).

## Wave 5: from cart to order

### 5.1 Cart and checkout
- **Issues:** #8 (cart, checkout). **Owns:** `lib/mishka_commerce/carts/` except
  `cart_reminder.ex`; `priv/kit_src/` for the Cart and checkout group;
  `controllers/checkout_controller.ex`.
- **Needs:** 2.2, 3.4, 4.1, 4.2, 4.3, 4.4. Upstream: core `feat/commerce-needs` for the visitor key
  (against Hex: signed-in carts only, guests are asked to sign in).
- **Tests:** the pricing pipeline's snapshot for the three sample stores (tax in prices, tax added,
  zero-decimal currency); `before_add` changes a line price; a hold only at checkout; **webhook
  twice and the return in between give one order**; an amount mismatch holds the order; a paused
  store refuses; a guest cannot read another visitor's cart with any param; rate limits.
- **Done when:** the truth test: a buyer pays in the sandbox and one order exists.
- **Walk:** buyer as guest and signed in: add, change quantity, a code, pick delivery, pay with a
  test card, land on thanks; sold-out between cart and pay gives a plain sentence; two tabs.

### 5.2 Orders and One order
- **Issues:** #26, #27, #9 (change, risk, test orders, notes). **Owns:**
  `live/admin/dashboard/orders/`, `order/`, `orders/__fragments/order_admin.ex`, `parts/orders/`
  (also the orders blocks on One customer and One product).
- **Needs:** 4.4, 2.2. **Tests:** tab counts in one read; New order wizard; change an order: cheaper
  refunds the difference, dearer makes a payment link (stubbed here, truth test in 6.2); risk hold
  and release; a note that names a user tells that user once; the seven places of #27 take a test
  plugin's parts and lose them when it is off.
- **Walk:** seller walks one order from paid to delivered with the one main button, changes it
  before packing, leaves a note; a packer role sees no refund button; master on All stores sees the
  store chip and money "at today's rate".

### 5.3 Emails
- **Issues:** #54, #14 (emails). **Owns:** `lib/mishka_commerce/mail/` (catalogue of emails, the
  sender over `MishkaCmsCore.Mail`, `EmailTemplate`), `plugin/email_channel.ex`,
  `live/admin/dashboard/emails/`.
- **Needs:** 4.4. **Tests:** a text changed in one language is what that language's buyer gets;
  `before_send` stops a mail; a retried job mails once (idempotency key); an invoice goes as a signed
  link while the core has no attachment; a switched-off email is not sent.
- **Walk:** seller edits the order confirmation, sees the live preview on a real order, sends a test.

### 5.4 Numbers base and the Overview
- **Issues:** #13 (aggregates, Overview), #23. **Owns:** `lib/mishka_commerce/numbers/` except
  `report_schedule.ex`; `numbers.ex`, `needs.ex`; `hooks/` for `dashboard:widgets`, `topbar:needs`,
  `topbar:search`; `live/admin/dashboard/overview/`; `parts/numbers/`.
- **Needs:** 4.4. Upstream: core `feat/commerce-needs` for customize (against Hex: fixed order, no
  Customize button).
- **Tests:** an order placed moves today's total in the same transaction; a refund moves it on its
  day; a test order does not; the rebuild repairs a planted drift; one read per card (query count);
  a test plugin's card can be hidden and moved.
- **Walk:** seller sees sales today move when an order is paid in another tab; hides and moves a
  card; the bell and "Needs you" show the same list; search finds an order by number.

## Wave 6: after the order

### 6.1 Fulfilment and shipments
- **Issues:** #10 (fulfilment, shipments, pickup), #44, #45. **Owns:** `delivery/shipment.ex`,
  `shipment_line.ex`, `tracking_event.ex`, `live/admin/dashboard/fulfilment/`, `shipment/`,
  `parts/delivery/`, `priv/kit_src/commerce-track-parcel/`.
- **Needs:** 5.2, 4.1. **Tests:** pack, hand over, deliver, each email once; a part shipment; a
  pickup order never offers a label; `before_label` refuses; lanes and Orders show the same rows.
- **Walk:** seller moves cards across lanes, packs in two parcels, marks handed over; buyer opens
  the tracking link.

### 6.2 Returns and refunds
- **Issues:** #11, #46, #47. **Owns:** `lib/mishka_commerce/returns/`, `pay/refund.ex`,
  `orders/document.ex` credit note action in `returns/__changes/`, `plugin/return_kind.ex`,
  `live/admin/dashboard/returns/`, `return/`, `parts/returns/`.
- **Needs:** 5.2, 6.1 for "delivered at" (same wave; reads through the code interface).
- **Tests:** a refund is one provider call under a retried job; never more than what is left under
  two refunds at once; a credit note per refund; store credit shows on the customer and is spent at
  the next checkout; a return outside the rules is refused with its reason; a full refund before
  shipping ends fulfilment.
- **Done when:** the truth test in the sandbox: asked, accepted, received, refunded, stock back; and
  a cheaper change of an order refunds the difference.
- **Walk:** seller decides, receives, refunds to the way paid and as credit; declines with a reason.

### 6.3 Abandoned carts
- **Issues:** #40, #41, #8 (left carts). **Owns:** `carts/cart_reminder.ex`,
  `carts/__changes/` for left and reminders, `controllers/cart_recover_controller.ex`,
  `live/admin/dashboard/carts/`, `cart/`.
- **Needs:** 5.1, 5.3, 4.2. **Tests:** a reminder is never sent without consent; never more than
  two; the recover link opens the cart for the new visitor and is single-purpose; "make it an order".
- **Walk:** seller sees why each cart stopped, sends a reminder by hand, sets the rule; buyer opens
  the link from the email and pays.

### 6.4 Buyer account and privacy
- **Issues:** #7 (account blocks), #11 (ask for a return), #12 (privacy). **Owns:** `priv/kit_src/`
  for the Account group, `buyers/privacy_request.ex`, `buyers/__changes/erase.ex`,
  `controllers/document_controller.ex`, `consent_controller.ex`, `parts/buyers/privacy.ex`.
- **Needs:** 5.2, 6.2 for the return form's action (same wave: 6.4 starts its return block after
  6.2's resource is merged).
- **Tests:** a buyer reads only their own orders, by policy; an erase removes what section 16 says,
  keeps the orders, is in Activity without the erased values; "send their data" makes one file.
- **Walk:** buyer sees orders, one order, addresses, asks for a return with a photo; seller erases a
  buyer (final, reason, a word to type).

## Wave 7: numbers, the store's own rules, extending, many stores

### 7.1 Live view, Reports, Payouts
- **Issues:** #24, #25, #53. **Owns:** `live/admin/dashboard/live/`, `reports/`, `payouts/`,
  `numbers/report_schedule.ex`, `plugin/report.ex`, `plugin/live.ex`, `templates/stream.ex` use.
- **Needs:** 5.4, 6.1. **Tests:** **one test reads sales today from the Overview, the Live view,
  Reports and Orders and gets one number**; pause holds the stream; a scheduled report arrives as a
  file link by the store's own mail provider; payouts page with Stripe and its plain state with
  PayPal only.
- **Walk:** seller watches an order move on the Live view, saves and schedules a report.

### 7.2 Custom fields and Rules
- **Issues:** #56, #57. **Owns:** `lib/mishka_commerce/custom/`, `plugin/field_kind.ex`,
  `plugin/rule_part.ex`, `live/admin/dashboard/fields/`, `rules/`, `parts/custom/` (the fields
  section on the product editor, order and customer).
- **Tests:** a field made here shows in the product editor, the export and the API; a rule "when
  stock is low, tell the buyer team" sends one notice; a rule never runs in the transaction it heard.
- **Walk:** seller adds a field of each type, a record type, a rule, and tries it on a real order.

### 7.3 Extend and Developers
- **Issues:** #15, #58, #59, #60. **Owns:** `lib/mishka_commerce/extend/`,
  `live/admin/dashboard/extend/`, `module/`, `developers/`, `templates/plugin_card.ex`,
  `docs/plugins/` (the events table, one page per plugin kind).
- **Needs:** every area's plugin kinds. API keys answer once lane 8.4 is on the host; until then the
  page makes and revokes keys and says the API address in plain words.
- **Tests:** one test plugin adds a flow step, an Orders filter, an Overview card and a report, and
  all four go when it is switched off for the store and stay for another store; a webhook is
  delivered, fails, is sent again; a key is shown once and only its hash is stored.
- **Walk:** seller switches a plugin off and sees its parts go; makes a key and a webhook.

### 7.4 Stores and plan
- **Issues:** #16, #61, #62, #63. **Owns:** `live/admin/dashboard/stores/`, `store/`, `plan/`,
  `limits.ex` (the Cloud answers), `plugin/plan_meter.ex`, `templates/store_card.ex`.
- **Tests:** a master makes a store with the wizard and its admin sees only that store; a paused
  store takes no order and says so on its shop pages; on Cloud a store at its product limit is told
  once; self-hosted shows no limit.
- **Walk:** master makes, pauses and opens a store; a store admin cannot open Stores at all.

## Wave 8: in and out, the phone, kinds, the API

### 8.1 Import and export (C14)
- **Issues:** #18. **Owns:** `lib/mishka_commerce/io/`, `plugin/io_format.ex`, `io_source.ex`,
  `shared/io_form.ex` (takes it over from 1.2), each area's `io.ex` mapping is written here, in
  `io/maps/<area>.ex`, so no area file is touched.
- **Tests:** an export of products imported into an empty store gives the same catalogue; a dry run
  changes nothing and names each problem row; a test plugin's format shows on every page's form.
- **Walk:** seller exports the rows shown, imports with a dry run, follows the run in Activity.
- **Open:** an import of 100,000 rows on a quiet machine, to its end. And its speed: within an hour it needs 28 rows a second, and on a busy
  Mac new products went in at 7 and new customers at 14 (`docs/agents/io.md`, "Measured"). Where to begin: the actions of a new product.

### 8.2 The phone (C13)
- **Issues:** #17, #64 to #69. **Owns:** `thumb_bar.ex` (from 1.2), `parts/mobile/`, and the narrow
  layout of each template in `templates/` (other lanes are done with them).
- **Tests:** at 390 px no page scrolls sideways and every control is at least 44 px (a check over the
  rendered pages); the bottom bar and "More" come from the same menu list.
- **Walk:** every page of the six phone issues at 390 px as seller and master.

### 8.3 Product kinds wired end to end
- **Issues:** #5 (`product_edit:kinds`), the contract of architecture section 7. **Owns:**
  `orders/__changes/fulfil.ex`, `orders/order_line.ex` trigger `:fulfil`, `parts/kinds/` (the line's
  state on One order, the buyer's part on the account order block), the Voucher stand-in's full
  contract, `docs/plugins/product-kinds.md`.
- **Needs:** 5.2, 6.2, 6.4.
- **Tests (with the stand-in):** a mixed cart, physical and voucher, paid once, is one order; the
  parcel ships; the voucher line is fulfilled once under a retried job; refunding the voucher line
  revokes it and leaves the parcel alone; a won dispute restores; with no kind plugin installed
  nothing of kinds shows anywhere.
- **Walk:** seller sells a voucher product beside a mug; buyer sees the code on the order page.

### 8.4 Host and core: what the API needs (repos `mishka_cms`, `mishka_cms_core`)
- **Goal:** the host reads its JSON:API domains from config instead of a hand-written list
  (`lib/mishka_cms_web/ash_json_api_router.ex:11`); the API pipeline asks extensions to resolve a
  bearer key to an actor through one installer event. Also, deferrable: mail attachments, a cookie
  "agreed" call, named roles (#20).
- **Branch:** `feat/commerce-needs` in each repo (the core one already exists from 1.4; this lane
  owns other files there).
- **Against Hex until merged:** keys are made and revoked, the API answers signed-in users as it
  does for every extension, emails carry signed links, tags of another company never fire, roles are
  Commerce's ready sets.

## Wave 9: Mishka Automation, and the digital goods adapter

### 9.1 Automation: triggers, step types, templates
- **Owns:** `lib/mishka_commerce/automation/` (`triggers.ex`, `steps/`, `templates/`, `usable.ex`),
  the "then: tell Automation" rule part, the workflows drawer on Order flow.
- **Needs:** Automation's master in `__extensions/`. Commerce still compiles without it (a CI job
  compiles with the dependency absent).
- **Tests:** every notice of `MishkaCommerce.Events` is offered as a trigger (a test compares the two
  lists); a workflow starts on "an order is paid" and runs the refund step; each step type passes
  Automation's `StepTypeCase`; a step acts with its run's actor and store and is refused across
  stores; with Automation off for a store nothing of it shows.
- **Walk:** seller adds a workflow on a step of the order flow, sees it run on a real order.

### 9.2 Automation: MCP hub tools, agent actions, knowledge
- **Owns:** `automation/hub_tools.ex`, `agent_actions.ex`, `knowledge.ex`.
- **Tests:** `HubToolCase` for each tool; a tool cannot do what its caller's permissions cannot; a
  tool of one store reads nothing of another; products and policies are indexed and a draft product
  is not.
- **Walk:** master opens the hub, calls "orders to ship" as a store's key, and is refused for
  another store.

### 9.3 Automation: AI jobs and Ask Automation
- **Owns:** `automation/jobs.ex`, `ask.ex`, `shared/ask_button.ex` (from 1.2), `parts/automation/`
  (the draft drawer per page).
- **Tests:** each job name is registered once; a draft changes nothing until accepted; accepting
  runs the ordinary action as the person; the button is absent where Automation is not usable;
  what is sent to the model holds no key and no more of a buyer than the job needs.
- **Walk:** seller asks for a product text, edits the draft, accepts; on a store without Automation
  the button is not there, on every page that has it in the design.

### 9.4 Digital goods adapter (separate repo)
- **Goal:** one shop when a digital goods package is installed beside Commerce. Built in that
  package, on its one branch and PR, against the `ProductKind` contract of lane 8.3. Commerce gets no
  code and no name from it.
- **Proof, end to end:** a mixed cart with a physical and a digital product, paid once, one order,
  the parcel shipped, the file downloaded, the digital line refunded and its access closed. And with
  the package removed, Commerce shows no dead part.

## Wave 10: hardening

### 10.1 Security
Every resource's policies read against section 3 (a script lists each action and who may run it);
every public route and block event tried as a guest, as another buyer and as another store; the
webhook with a wrong, an old and a replayed signature; signed tokens past their age; the cart with
forged params; rate limits; `mix sobelow`; keys never in a log, a broadcast or telemetry (a test
greps captured output); a `/security-review` of the whole diff.

### 10.2 Queries and concurrency
Query counts for every list and record page with 1, 50 and 500 rows (`Test.queries/1`), no N+1; the
indexes of section 4 checked against the real reads with `EXPLAIN` on the sample world; the last
unit, the single-use code, the credit spend and the place action each run with
`--repeat-until-failure 300` and under `+S 2:2`; a webhook storm of the same event; `mix test
--slowest 20` with nothing over a second.

### 10.3 Accessibility, phone width, right to left, the design sweep
Keyboard through every page; labels, focus and contrast; 390 px; the right-to-left store; then every
page beside its board in every real state, and every row of "How pages connect" (#3) walked.

### 10.4 Upstream the generic parts, the plugin author docs, the truth tests
What proved generic goes to gervaz (`feat/commerce-needs` there: saved views, export, edit in the
row, drag to reorder, the lanes template, the wizard review) as #19 asks, each as an issue with
example code; Commerce keeps working on its own pieces until a release. The docs for plugin authors
(`docs/plugins/`): every event, every kind, its contract case, a worked example. Each payment truth
test run once more against the sandbox.

## What may wait without leaving a page half done

| Upstream work | If it waits |
|---|---|
| gervaz parts (#19) | nothing: Commerce's own pieces do the job |
| core mail attachments | emails carry a signed link to the file |
| core named roles | Commerce's ready permission sets |
| core cookie "agreed" | no tag of another company fires; Commerce ships none |
| mishka_pay field labels, refund and payout events | generic labels; events matched from the inbox |
| mishka_pay offline provider | no offline way is listed |
| mishka_pay wallet domains, a fuller second provider | not on any page |

What may not wait: the core's visitor key (guest cart), the shared customize mode (Overview), the
host's JSON:API list and key resolver (Developers "a key works").

## Every issue and its lane

| Issue | Lane | Issue | Lane | Issue | Lane |
|---|---|---|---|---|---|
| #3 | 1.2, 10.3 | #4 C0 | 1.1, 1.3 | #5 C1 | 2.1, 3.x |
| #6 C2 | 2.2 | #7 C3 | 4.3, 6.4 | #8 C4 | 5.1, 6.3 |
| #9 C5 | 4.4, 5.2 | #10 C6 | 4.1, 6.1 | #11 C7 | 6.2, 6.4 |
| #12 C8 | 2.3, 4.2, 6.4 | #13 C9 | 5.4, 7.1 | #14 C10 | 2.4, 5.3, 7.2 |
| #15 C11 | 7.3, 9.x | #16 C12 | 7.4 | #17 C13 | 8.2 |
| #18 C14 | 8.1 | #19 | 1.2, 10.4 | #20 | 1.4, 8.4 |
| #21 | 1.5 | #22 | 9.x | #23 | 5.4 |
| #24, #25, #53 | 7.1 | #26, #27 | 5.2 | #28 | 4.4 |
| #29, #30 | 3.1 | #31 | 3.2 | #32, #33 | 3.3 |
| #34 | 3.4 | #35, #36, #37 | 2.2 | #38 | 4.3 |
| #39, #55 | 2.4 | #40, #41 | 6.3 | #42, #43 | 4.1 |
| #44, #45 | 6.1 | #46, #47 | 6.2 | #48, #49 | 2.3 |
| #50, #51, #52 | 4.2 | #54 | 5.3 | #56, #57 | 7.2 |
| #58, #59, #60 | 7.3 | #61, #62, #63 | 7.4 | #64 to #69 | 8.2 |
