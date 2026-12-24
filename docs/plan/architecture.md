# Mishka Commerce: architecture

The one design every builder works from. It names modules, resources, events and shared pieces so
parallel lanes do not invent them twice. It holds no code. Where it and a page issue differ on what a
page shows, the page issue wins; where they differ on a name or a shape, this page wins and the
difference is a `FRICTION.md` row.

Status: the shape to build. Checked against the local checkouts on 2026-12-21. Paths that start with
`core:`, `gervaz:`, `installer:`, `pay:` or `automation:` are in the `__extensions/` folder of the CMS
checkout (`mishka_cms_core`, `mishka_gervaz`, `mishka_installer`, `mishka_pay`, `mishka_automation`).

Read with it: [build-order.md](build-order.md) (who builds what, when), [risks.md](risks.md),
the ADRs in [../adr/](../adr/README.md).

## 1. What the code under us really offers

Facts the issues got wrong or that changed since they were written. Rely on these, not on the issue
text.

| Topic | Fact today | Where |
|---|---|---|
| gervaz saved views, export, edit in the row, drag to reorder, lanes, read mode, head cards | not built. `features` accepts `:export`, `:reorder`, `:inline_edit` as names only, no code reads them | `gervaz:lib/mishka_gervaz/table/dsl/presentation.ex:126-160` |
| gervaz wizard review step | `summary true` is stored and verified, nothing draws it | `gervaz:lib/mishka_gervaz/form/entities/step.ex` |
| gervaz that does exist | `switchable_templates`, `Templates.MediaGallery`, tabs with counts, `bulk_actions`, `realtime` (with `also`), form modes `:standard`, `:tabs`, `:wizard` with `step ... save true`, `url_sync`, custom field types by module, `:relation` search, `:key_list`, `:nested`, `:choice_cards`, `:upload` | `gervaz:lib/mishka_gervaz/table/dsl/`, `form/types/field.ex`, `form/dsl/layout.ex:103` |
| A custom UI adapter | `use MishkaGervaz.Behaviours.UIAdapter, fallback: MishkaCmsCoreWeb.UIAdapters.Admin` | `gervaz:lib/mishka_gervaz/behaviours/ui_adapter.ex:11-62`, `automation:lib/mishka_automation_web/ui_adapter.ex:66` |
| Parts of a page from plugins | `PageParts.all(page, kind, context)` on `"dashboard:page_parts"`; 13 kinds | `core:lib/mishka_cms_core_web/live/admin/page_parts.ex:161-173` |
| Dashboard customize mode | locked in the dashboard page; the layout key is fixed to `dashboard.layout.<user_id>` | `core:lib/mishka_cms_core/dashboard/widget.ex:1007` |
| Named roles, a cookie "agreed" call, a money helper, API keys with scopes | not in the core | checked 2026-12-21 |
| Mail attachments | no option in `Mail.email/2`; `about:` and `idempotency_key:` exist | `core:lib/mishka_cms_core/mail.ex` |
| A plugin on or off for one site | not in mishka_installer: a plugin's status is global. An extension is on or off per site: `Install.Extensions.active?/2` | `core:lib/mishka_cms_core/install/extensions.ex:386-396` |
| `Hook.call/3` | options `cannot_run:`, `raised:`, `meta:`; no timeout; a raise stops the chain and answers `raised:`; an `exit` or `throw` is not caught | `installer:lib/event/hook.ex:465-525` |
| Public pages | a kit component is a database row from `priv/cms_ui_kits/*.json`; `stateful: true` makes a LiveComponent that reads and writes Ash as the visitor and may handle events | `core:` kit runtime, the blog's comments block |
| What a public page knows of a guest | `current_user` or nil, the page, its params. No session, no cookie, no visitor id reaches a block | `core:lib/mishka_cms_core/runtime/page_source.ex:20-60,154` |
| Public routes | `routes(:public)`: browser pipeline, session, CSRF, no gate plug. `routes(:api)`: no session, gated per site. Verbs and `:live` only, no `forward` | `core:lib/mishka_cms_core/extension_router.ex:112-115` |
| JSON:API | routes are declared in the domain (`json_api do routes`), and the host router lists its domains by hand | host `lib/mishka_cms_web/ash_json_api_router.ex:11` |
| Queues | an extension declares `env: [oban_queues: [...]]` in `application/0`; the core merges them | `core:lib/mishka_cms_core/runtime/handlers/boot_handler.ex:276` |
| mishka_pay money | `%Money{}` of ex_money (Decimal), not integer minor units; `MishkaPay.Money.from_minor/2,3`, `to_minor/1,2` | `pay:lib/mishka_pay/money.ex` |
| mishka_pay keys | the plugin gets `(provider, tenant)` only and answers the `mode`; there is no test or live argument | `pay:lib/mishka_pay/credentials.ex:172-233` |
| mishka_pay provider settings | no settings struct per provider; one shared `MishkaPay.Credentials` | `pay:lib/mishka_pay/credentials.ex:102-166` |
| mishka_pay offline payment | none. Two providers ship: Stripe (39 capabilities) and PayPal (checkout, refund, subscription, webhook) | `pay:lib/mishka_pay/providers/` |
| mishka_pay tax, payouts, disputes, risk, credit notes, Connect, payment links | Stripe only | `pay:lib/mishka_pay.ex` |
| mishka_pay inbox | an Ash resource the host owns (`MishkaPay.Ash.Resource`, `kind :inbox`), global, identity `[:provider, :event_id]`; queue `mishka_pay_inbox` | `pay:lib/mishka_pay/ash/kinds.ex:356,771` |
| mishka_pay events | `mishka_pay:payment:changed` and `mishka_pay:<kind>:changed` fire for every listener in the node; there is no refund or payout event | `pay:lib/mishka_pay/events.ex` |
| mishka_pay refunds | one refund per payment unless the keys say `refunds: :many`, then each refund needs its `reference` | `pay:lib/mishka_pay/provider_kit.ex:42-55` |
| Automation triggers | any installer event with a literal name of three parts or more can start a workflow; `before_*` is not offered. `MishkaAutomation.Triggers.heard/3` does not exist | `automation:lib/mishka_automation/triggers/events.ex:50-58,416` |
| Automation "ask a model" | built: `MishkaAutomation.AI.Call.text/2` and `object/2` with a job name; jobs join on `"automation:model_jobs"`. There is no stored draft | `automation:lib/mishka_automation/ai/call.ex:182-186` |
| "Can Automation be used here" | no single function: `Code.ensure_loaded?/1`, `Install.Extensions.installed?/2`, `MishkaAutomation.Settings.Switch.on?/1` | `automation:lib/mishka_automation/settings/switch.ex:49` |
| Automation's log | own rows and `activity:sources`, not AshEvents. Mishka Document does use AshEvents | `automation:lib/mishka_automation/activity.ex:21` |

## 2. Folder and module map

One folder per **area**. An area owns its resources, changes, jobs, plugins, pages and tests, so a
lane that owns an area touches no file of another (ADR 0003).

```
lib/mishka_commerce.ex                      MishkaCommerce: the Ash domain; fragments: one per area
lib/mishka_commerce/
  application.ex                            plugins/0 = Areas.plugins/0; start/2
  repo.ex
  areas.ex                                  MishkaCommerce.Areas: the list of area modules, and
                                            plugins/0, routes/1, menu/0, topics/0, samples/0 folded
                                            over them
  events.ex                                 every "commerce:*" name, once (section 7)
  plugin_run.ex                             MishkaCommerce.PluginRun: ask/4, tell/3, kinds/2
  plugins.ex                                MishkaCommerce.Plugins: all/2, fetch/3, infos/2, on?/2
  plugin/                                   one contract module per plugin kind (section 7)
  permissions.ex                            names, areas/0, roles/0 (ready sets of permissions)
  provision.ex                              manifest/0, ensure!/3; hooks/install.ex calls it on
                                            "installer:extension:install"
  topics.ex                                 MishkaCommerce.Topics: every PubSub topic, once
  money.ex                                  MishkaCommerce.Money (section 5)
  numbers.ex                                MishkaCommerce.Numbers: every shared number, one read each
  needs.ex                                  MishkaCommerce.Needs: the "Needs you" list
  limits.ex                                 MishkaCommerce.Limits: plan and usage, asked by every cap
  settings.ex                               MishkaCommerce.Settings: get/put helpers; the keys are each
                                            area's own (Area.settings/0), folded for "settings:register"
  event_log.ex                              MishkaCommerce.EventLog (AshEvents)
  _helpers.ex, __helpers/                   MishkaCommerce.Helpers, Helpers.StoreField, Helpers.FormStore
  resources/__fragments/policies.ex         one policy fragment per permission area, of one shape
  resources/__checks/, __changes/, __validations/   shared by more than one area
  hooks/                                    hooks on CMS events that belong to no one area
                                            (install, settings, sidebar status, doctor, seed, search,
                                            needs)
  test/                                     the test kit, shipped in lib (section 15)
  <area>/                                   one folder per area, below
    area.ex                                 MishkaCommerce.<Area>.Area: plugins/0, routes/1, menu/0,
                                            settings/0, topics/0, samples/0, listeners/0 (modules with
                                            heard/3 that hear every notice, as the store's rules do)
    domain.ex                               MishkaCommerce.<Area>.Domain: a Spark fragment of the domain
    <resource>.ex                           MishkaCommerce.<Area>.<Resource>
    __changes/ __validations/ __calculations/ __preparations/ __fragments/ __helpers/
    hooks/                                  the area's hooks on CMS and commerce events
    samples.ex                              the area's dev sample rows
lib/mishka_commerce_web/
  routes.ex                                 @behaviour MishkaCmsCore.ExtensionRouter; folds Areas.routes/1
  sidebar_menu.ex                           "sidebar:menus"; folds Areas.menu/0, two levels as in #3
  ui_adapter.ex                             MishkaCommerceWeb.UIAdapter (section 10)
  components.ex, design.ex                  shared pieces and the one set of tones and pill words
  slots.ex                                  MishkaCommerceWeb.Slots: draws a place a plugin fills
  templates/                                custom gervaz table templates, column and action types
  form_templates/                           custom gervaz form templates
  field_types/                              custom gervaz field types
  parts/<area>/                             page parts an area puts on its own and on other pages
  controllers/                              public action routes and the webhook route
  live/admin/dashboard/<page>/              index.ex + index.html.heex, show.ex + show.html.heex
priv/kit_src/<component>/                   one folder per shop block: template, attrs, helpers
priv/cms_ui_kits/mishka_commerce.json       the bundle built from kit_src (never edited by hand)
```

### Areas

| Area | Module prefix | Resources | Stage |
|---|---|---|---|
| store | `MishkaCommerce.Store` | `StoreProfile`, `SavedView` | C0, C12 |
| catalogue | `MishkaCommerce.Catalogue` | `Product`, `OptionType`, `Variant`, `ProductText`, `Photo`, `Bundle`, `RelatedProduct`, `Collection`, `CollectionRule`, `CollectionItem` | C1 |
| stock | `MishkaCommerce.Stock` | `Location`, `StockLevel`, `StockMove`, `Hold`, `Batch`, `BatchLine`, `BackInStockRequest` | C1 |
| pay | `MishkaCommerce.Pay` | `InboxEvent`, `WebhookRejection`, `Payment`, `Dispute`, `Refund`, `TaxRegistration` | C2 |
| storefront | `MishkaCommerce.Storefront` | `SearchTerm`, `VisitDay` | C3 |
| carts | `MishkaCommerce.Carts` | `Cart`, `CartLine`, `CartReminder` | C4 |
| orders | `MishkaCommerce.Orders` | `Order`, `OrderLine`, `OrderEvent`, `FlowStep`, `Document` | C5 |
| delivery | `MishkaCommerce.Delivery` | `ShippingZone`, `ShippingRate`, `Carrier`, `PickupPoint`, `Shipment`, `ShipmentLine`, `TrackingEvent` | C6 |
| returns | `MishkaCommerce.Returns` | `Return`, `ReturnLine` | C7 |
| buyers | `MishkaCommerce.Buyers` | `Customer`, `Address`, `CustomerNote`, `CustomerEvent`, `Consent`, `Segment`, `SegmentMember`, `StoreCredit`, `PrivacyRequest` | C8 |
| offers | `MishkaCommerce.Offers` | `Discount`, `DiscountCode`, `DiscountUse` | C8 |
| numbers | `MishkaCommerce.Numbers` (folder `numbers/`) | `DayTotal`, `HourTotal`, `ReportSchedule` | C9 |
| mail | `MishkaCommerce.Mail` | `EmailTemplate` | C10 |
| custom | `MishkaCommerce.Custom` | `CustomField`, `RecordType`, `Record`, `Rule` | C10 |
| extend | `MishkaCommerce.Extend` | `ApiKey`, `Webhook`, `WebhookDelivery`, `PluginDay` | C11 |
| io | `MishkaCommerce.Io` | `Run` | C14 |
| automation | `MishkaCommerce.Automation` | none | C11, last wave |

Names differ from the stage issues in three places, on purpose: `LocalDelivery` and `Box` are not
resources (the page issue #42 keeps the local delivery rule and the boxes in the store's settings, and
a page issue wins); `CollectionItem`, `BatchLine`, `Hold`, `Refund`, `SegmentMember`, `CustomerEvent`,
`DayTotal`, `HourTotal`, `PluginDay`, `Record` and `Io.Run` are added because a page needs their rows.

## 3. Tenancy, policies, permissions

- Every resource: `multitenancy do strategy :attribute; attribute :site_id; global? false end`, a
  private `site_id`, `primary_key_type :uuid_v7` as the blog's resources
  (`mishka_blog/lib/mishka_blog/resources/tag.ex:175`).
- The two exceptions are `Pay.InboxEvent` and `Pay.WebhookRejection`: mishka_pay asks for a global
  inbox (its `usage-rules/ash.md`), no person reads them without a site filter, and their policies let
  in only AshOban and a master. They carry the mishka_pay tenant as text (ADR 0005).
- **One policy fragment per permission area**, in `lib/mishka_commerce/resources/__fragments/`:
  `MishkaCommerce.Resources.Fragments.<Area>Policies` for `Catalogue`, `Stock`, `Order`, `Refund`,
  `Delivery`, `Return`, `Customer`, `Discount`, `Payment`, `Payout`, `Storefront`, `Settings`,
  `Extend`, `Developer`, `Store`, `Plan`, `Erase`. A fragment gives: the multitenancy block, the
  `site` relationship, the read policy (`AccessPermissions` with both `admin:dashboard:commerce:<area>`
  and `admin:api:commerce:<area>`), the write policy, the site fence, and a master's reads
  `:master_read` and `:master_get` (`multitenancy :bypass`,
  `validate {TenantContext, require_master: true}`). The write twins of a master stay in the resource:
  only it knows what they accept, and the core's permission check reads `TenantContext` and
  `TenantFromSite` off the action itself.
- A resource names its fragment and nothing else for the admin's policy. An action that is not the
  admin's says so by its name, and its policy stands in the resource: `public_...` (a visitor's:
  `:public_read`, `:public_get`, filtered to what a visitor may see, never the admin read with a
  bypass), `my_...` (a signed-in buyer's own) and `system_...` (a job's, a webhook's, a signal's).
  `MishkaCommerce.Resources.Checks.AdminAction` keeps the area's policies off those three. One that
  has no policy of its own is refused to everybody.
- A `system_` action (a job's step, a webhook's sync, a signal's listener) forbids every actor and lets
  in `AshOban.Checks.AshObanInteraction` or the signal. `authorize?: false` appears nowhere outside
  the documented lookups of the test kit.
- Master and site: test `AdminSite.master?/1`, never `site_id == nil`. A master with a store picked
  uses the tenant action, not the `master_*` twin (both are Automation `FRICTION.md` rows).
- **Permissions** (`MishkaCommerce.Permissions`): `admin:dashboard:commerce:<area>` and
  `admin:api:commerce:<area>` for catalogue, stock, order, refund, delivery, return, customer,
  discount, payment, payout, storefront, settings, extend, developer, store, plan, erase; plus
  `admin:dashboard:commerce:*`. Written whole, never glued.
- **Roles until the core has named roles**: `Permissions.roles/0` returns ready sets
  (`shop_manager`, `packer`, `support`, `bookkeeper`) as lists of permission names. One store (#62)
  gives a set to a CMS user by writing the core's `UserPermission` rows, and counts people per set by
  comparing their rows with the sets. Nothing new is stored.
- **Buyer rights**: a buyer is a CMS site user with no admin permission. Buyer actions are named
  (`:my_orders`, `:my_order`, `:my_ask_return`, `:my_addresses`) and filter on
  `customer.user_id == ^actor(:id)`. A guest reaches only cart actions, by the visitor key (section 12).

## 4. Resources

Every row has `id`, `site_id`, `inserted_at`, `updated_at` unless said. Money is a pair
`<name>_minor :integer` and one `currency :string` per row (section 5). "SM" marks an
AshStateMachine. "Log" marks a resource in the AshEvents log. Indexes are named for the read that
needs them; add one only with that read.

### store

| Resource | Attributes | Identities and indexes | Notes |
|---|---|---|---|
| `StoreProfile` | `currency`, `time_zone`, `legal_name`, `address` (plain text of at most 200, as #55 draws it), `phone`, `order_prefix`, `last_order_number`, `last_invoice_number`, `last_credit_note_number`, `state` (`setting_up`, `open`, `paused`, `closed`), `paused_reason`, `goal_minor`, `plan`, `coming_plan`, `home_country`, `weight_unit` | unique `[:site_id]` | Log. One row a store, made by `:install` alone, so it has no create form. `legal_name` and `address` are empty until its keeper fills them, which its form then asks for. Counters move only by atomic update inside the action that uses the number. Every plain switch is a core setting, not a column (ADR 0010) |
| `ShownCurrency` | `code`, `rate` (one unit of the store's currency in it, 8 decimals), `rate_from` (the currency it was typed for), `rate_at`, `on` | unique `[:site_id, :code]` | Log. A currency a visitor reads prices in; never used for a charge |
| `SavedView` | `page` (the list key), `name`, `filters` (dynamic_field), `columns`, `sort`, `scope` (`mine`, `store`), `user_id`, `position` | unique `[:site_id, :page, :user_id, :name]` | used by every list and by Reports |

### catalogue

| Resource | Attributes | Relations | Identities and indexes | Notes |
|---|---|---|---|---|
| `Product` | `kind` (text, a product kind key: `physical` by default), `status` (`draft`, `live`, `hidden`, `archived`), `type`, `customs_code`, `tax_kind`, `count_stock`, `sold_out_way` (`stop`, `pre_order`, `tell_me`), `pre_order_ship_by`, `pre_order_cap`, `set_price_way`, `set_percent_off`, `related_way`, `tags`, `custom` (dynamic_field), `kind_data` (dynamic_field, owned by the kind's plugin), `published_at`, `draft_step`, `version` | has_many variants, texts, photos, option types, parts, related; many_to_many collections through `CollectionItem` | index `[:site_id, :status, :inserted_at]`, `[:site_id, :type]`, GIN on `tags` | Log. Its parts are written only by its own save (ADR 0019). `:publish` asks `commerce:product:before_publish`. A wizard draft is `status: :draft` with `draft_step` |
| `ProductText` | `language`, `name`, `tagline`, `description`, `slug`, `former_slugs`, `seo_title`, `seo_description`, `state` (`live`, `draft`) | belongs_to product | unique `[:product_id, :language]`; unique `[:site_id, :language, :slug]` | one row a language; no row is "not translated". The address is one a language (ADR 0019) |
| `OptionType` | `name`, `values` (list), `position` | belongs_to product | unique `[:product_id, :name]` | at most 3 a product |
| `Variant` | `sku`, `option_values` (map), `price_minor`, `compare_at_minor`, `cost_minor`, `barcode`, `weight_grams`, `low_from`, `position`, `active`, `kind_data`, `version` | belongs_to product; has_many stock levels | unique `[:site_id, lower(sku)]`; unique `[:product_id, :option_values]`; index `[:site_id, :barcode]` | Log. A product always has at least one, and 24 at most |
| `Photo` | `media_id` (the core's media row), `alt`, `position`, `variant_id` | belongs_to product | index `[:product_id, :position]` | no file of our own |
| `Bundle` | `quantity` | belongs_to `product` (the set), belongs_to `part_variant` | unique `[:product_id, :part_variant_id]` | a set has no stock level; "to sell" is the smallest of `part to sell / quantity` |
| `RelatedProduct` | `position`, `source` (`hand`, `bought_together`) | product, related product | unique pair | |
| `Collection` | `kind` (`hand`, `rule`), `match` (`all`, `any`), `sort`, `slug`, `texts` per language as `ProductText` does (own rows are not needed: `names` guarded sub_field list by language), `in_menu`, `menu_position`, `on_home`, `hidden`, `note` | has_many rules, items | unique `[:site_id, :slug]` | Log |
| `CollectionRule` | `field`, `op`, `value` | belongs_to collection | | a rule kind of a plugin joins on `commerce:collections:rules`; a rule compiles to an Ash filter, never to SQL text |
| `CollectionItem` | `position` | collection, product | unique `[:collection_id, :product_id]` | only for `kind: :hand` |

### stock

| Resource | Attributes | Identities and indexes | Notes |
|---|---|---|---|
| `Location` | `name`, `note`, `main`, `active` | unique `[:site_id, lower(name)] where active`; partial unique `[:site_id] where main` | the Shop is made with the store; at most 6 places. Removing one makes it inactive, as its moves name it |
| `StockLevel` | `on_shelf`, `held`, `pre_ordered` | unique `[:variant_id, :location_id]` | check constraints `on_shelf >= 0`, `held >= 0`, `held <= on_shelf`. Changed by `Stock.Levels.shift/5` alone |
| `StockMove` | `kind` (`start`, `received`, `counted`, `damaged`, `gift`, `correction`, `sold`, `returned`, `moved_out`, `moved_in`), `quantity` (signed), `before`, `after`, `note`, `actor_id`, `group_id`, `undoes_id`, `source_type`, `source_id` | index `[:variant_id, :inserted_at]`; unique per source and per undone group | It is the log: written to alone. What was done in one go shares a `group_id`, and an undo writes the opposite |
| `Hold` | `state` (`held`, `taken`, `released`), `expires_at`, `cart_id`, `order_id` | one living hold a cart, one an order | one row a checkout, so it ends once (ADR 0024). Has many `HoldLine` (`variant_id`, `location_id`, `ahead`, `quantity`) |
| `StockMark` | `state`, the state a variant was last told in | unique `[:variant_id]` | what makes `ran_low` and `came_back` once a crossing |
| `Batch` | `state` SM (`expected`, `received`, `cancelled`), `name`, `supplier`, `note`, `expected_on`, `location_id`, `group_id` | index `[:site_id, :state, :expected_on]` | has_many `BatchLine` (`variant_id`, `quantity`) |
| `BackInStockRequest` | `email` (sensitive), `language`, `state` (`asked`, `waiting`, `told`), `key`, `mailbox_id`, `asked_at`, `consented_at`, `told_at` | unique `[:variant_id, :mailbox_id]` | ADR 0025. Told once when units can be sold again |
| `Shelf` | reads the variants' table | none of its own | a variant with its numbers, under the stock's permission: the list of the Stock page |

`Store.Mailbox` (`address_hash`, `key`, `stopped_at`, `asks`, `asks_since`; unique `[:site_id, :address_hash]`) says whether a
store may write to an address (ADR 0025). Every email that is not about an order asks `Store.Mailboxes.quiet?/2`.

### pay

| Resource | Attributes | Notes |
|---|---|---|
| `InboxEvent` | as `MishkaPay.Ash.Resource` `kind :inbox` gives | global. Identity `[:provider, :event_id]` today; the pay lane adds the tenant (build order) |
| `WebhookRejection` | `kind :webhook_rejection` | global; listed on One provider (#36) |
| `Payment` | `kind :payment` plus `order_id`, `cart_id`, `key_set` (`test`, `live`), `way` (the provider method), `fee_minor`, `risk_level` | tenant by `site_id`; unique `[:provider, :provider_id]`. Written only by its sync actions |
| `Checkout` | one attempt to pay: `cart_id`, `cart_version`, `attempt`, `snapshot` (frozen, sensitive), `total_minor`, `currency`, `provider`, `method`, `key_set`, `state` (ADR 0020), `payment_id`, `order_id`, `for_order_id` (it pays an order that is there) | unique: one payable attempt of a cart, one order of a cart, one cart of an order | written before the provider is asked; its id is the `reference` |
| `Dispute` | `kind :dispute` plus `order_id` | Stripe only today |
| `Refund` | `amount_minor`, `currency`, `reason`, `way` (`provider`, `by_hand`, `store_credit`), `state` SM (`pending`, `sent`, `failed`), `provider_ref`, `restock`, `email_buyer`, `actor_id`, `failure` | belongs_to order, payment, return (optional). The row is made first, and its id is the `reference` of `MishkaPay.refund/1` (section 6) |
| `TaxRegistration` | `country`, `region`, `tax_number`, `state`, `provider_ref` | mirrors the provider's registration |

### carts

| Resource | Attributes | Identities and indexes | Notes |
|---|---|---|---|
| `Cart` | `state` SM (`open`, `checking_out`, `ordered`, `left`, `won_back`, `deleted`), `stage` (`cart`, `address`, `delivery`, `payment`), `visitor_key_hash`, `customer_id`, `email` (sensitive), `language`, `currency`, `device`, `came_from`, `ship_to` (guarded sub_field), `delivery_choice` (guarded), `discount_code`, `credit_minor`, `snapshot` (guarded, section 5; the working one: each `Pay.Checkout` keeps its own frozen copy, and the order is written from that), `checkout_ref`, `checkout_attempt`, `left_at`, `reminded_count`, `offer_code`, `key_set` | partial unique `[:site_id, :visitor_key_hash] where state in [:open, :checking_out]`; same for `customer_id`; index `[:site_id, :state, :updated_at]` | not in the log (personal data, short life) |
| `CartLine` | `quantity`, `unit_price_minor`, `price_source` (`catalogue` or the plugin key that changed it), `custom` | unique `[:cart_id, :variant_id]` | `commerce:cart:before_add` may change the price or refuse |
| `CartReminder` | `step` (1, 2), `sent_at`, `by` (`rule`, user id), `opened_at`, `code`, `mail_delivery_id` | unique `[:cart_id, :step]` | the identity is why a reminder is sent once |

### orders

| Resource | Attributes | Identities and indexes | Notes |
|---|---|---|---|
| `Order` | `number`, `cart_id`, `customer_id`, `email`, `language`, `currency`, `payment_state` (`awaiting`, `paid`, `partly_refunded`, `refunded`, `failed`, `cancelled`), `step_key`, `step_since`, `hold_reason` (`risk`, `amount_mismatch`, `plugin`, `by_hand`, nil), `test`, `pickup_point_id`, `delivery_way`, `ship_to` and `bill_to` (guarded), `items_minor`, `discount_minor`, `delivery_minor`, `tax_minor`, `total_minor`, `refunded_minor`, `due_minor`, `tax_included`, `discount_code`, `way_to_pay`, `provider`, `channel` (`shop`, `admin`, `import`, `api`), `placed_at`, `custom` | unique `[:site_id, :number]`; unique `[:site_id, :cart_id]` (nil allowed many); index `[:site_id, :payment_state, :placed_at]`, `[:site_id, :step_key]`, `[:customer_id, :placed_at]` | Log. Totals are frozen at place; only `:change`, `:refund` and payment sync touch them |
| `OrderLine` | `variant_id`, `product_id`, `name`, `variant_name`, `sku`, `kind`, `quantity`, `unit_price_minor`, `discount_minor`, `tax_minor`, `total_minor`, `weight_grams`, `state` (`to_pack`, `packed`, `sent`, `handed_over`, `given_back`, `sold_out`, `not_shipped`), `shipped_quantity`, `returned_quantity`, `fulfilment_ref`, `fulfilment_state`, `custom` | index `[:order_id]`, `[:site_id, :product_id, :inserted_at]` | names and prices are copies: a later product change never rewrites an order |
| `OrderEvent` | `kind` (`placed`, `paid`, `step`, `note`, `changed`, `refund`, `email`, `risk`, `hold`, `released`, `shipment`, `return`, `document`, `plugin`), `step_key`, `words` (a `gettext_noop` id and its values), `detail`, `actor_id`, `plugin_key`, `told_user_ids` | index `[:order_id, :inserted_at]`, `[:site_id, :inserted_at]` | insert only. It is the timeline, the Live view stream and the source of step times |
| `FlowStep` | `key`, `name`, `first_name` (the built-in name), `kind` (`core`, `plugin`, `store`), `plugin_key`, `position`, `who` (a role key), `target_hours`, `buyer_sees`, `lane` (`pick`, `pack`, `packed`, `way`, nil), `active` | unique `[:site_id, :key]`; index `[:site_id, :position]` | install seeds the core steps `placed`, `paid`, `packed`, `shipped`, `delivered` (ADR 0008) |
| `Document` | `kind` (`invoice`, `credit_note`), `number`, `order_id`, `refund_id`, `snapshot` (guarded: seller, buyer, lines, tax, totals, language), `total_minor`, `issued_at` | unique `[:site_id, :kind, :number]`; unique `[:refund_id]` | insert only. A test order gets none. The file is drawn from the snapshot on demand (ADR 0015) |

### delivery

| Resource | Attributes | Identities and indexes | Notes |
|---|---|---|---|
| `ShippingZone` | `name`, `countries` (list), `regions`, `paused`, `customs` (guarded) | unique `[:site_id, :name]` | a country is in at most one live zone (validation) |
| `ShippingRate` | `name`, `kind` (text: `flat`, `by_weight`, `free_from`, or a plugin's), `settings` (guarded `conditional_field` by kind), `days_from`, `days_to`, `offered`, `position`, `carrier_id` | index `[:zone_id, :position]` | the example in `docs/agents/guarded-struct.md` is this shape |
| `Carrier` | `key` (`own` or a plugin's), `name`, `tracking_url`, `active` | unique `[:site_id, :key]` | a carrier with live rates or labels is a plugin |
| `PickupPoint` | `name`, `address`, `hours`, `ready_in_hours`, `active` | unique `[:site_id, :name]` | |
| `Shipment` | `state` SM (`packed`, `ready_for_pickup`, `handed_over`, `on_its_way`, `delivered`, `problem`, `sent_back`, `cancelled`), `carrier_id`, `service`, `tracking_number`, `weight_grams`, `postage_minor`, `box`, `label_ref`, `label_bought_at`, `problem`, `trace_asked_at`, `delivered_at`, `email_tracking` | index `[:order_id]`, `[:site_id, :state]`, `[:site_id, :tracking_number]` | Log. `:buy_label` asks `commerce:shipment:before_label` and is final. A pickup shipment has no label action at all |
| `ShipmentLine` | `order_line_id`, `quantity` | unique `[:shipment_id, :order_line_id]` | the sum over an order line's shipments can never pass its quantity (atomic validation) |
| `TrackingEvent` | `state`, `place`, `happened_at`, `source` (`carrier`, `by_hand`) | unique `[:shipment_id, :state, :happened_at]` | the identity makes a carrier's repeat harmless |

### returns

| Resource | Attributes | Notes |
|---|---|---|
| `Return` | `number`, `state` SM (`asked`, `accepted`, `declined`, `on_its_way_back`, `received`, `refunded`, `closed`), `reason` (a key of `commerce:returns:reasons`), `wants` (`money`, `store_credit`, `replacement`), `way_back` (`label`, `bring`, `keep`), `decline_reason`, `asked_by` (`buyer`, user id), `asked_at`, `photos` (media ids), `order_id`, `customer_id` | Log. unique `[:site_id, :number]`; index `[:site_id, :state]`. `:accept` asks `commerce:return:before_accept` |
| `ReturnLine` | `order_line_id`, `quantity`, `condition` (`fit_to_sell`, `written_off`, nil) | the quantity is within what was delivered and not yet returned |

### buyers and offers

| Resource | Attributes | Identities and indexes | Notes |
|---|---|---|---|
| `Customer` | `user_id` (the CMS user, optional for a guest), `email`, `name`, `local_name`, `phone`, `tags`, `blocked`, `block_reason`, `no_tax`, `tax_number`, `language`, `erased_at`, `merged_into_id`, `custom`; aggregates `orders_count`, `spent_minor`, `last_order_at` | unique `[:site_id, :email] where is_nil(erased_at)`; unique `[:site_id, :user_id]` | not in the AshEvents log; its story is `CustomerEvent` (ADR 0012). An account claims a guest's row by a proven email only (ADR 0021); a merge moves everything (ADR 0022). The aggregates over orders come with lane 4.1 |
| `Address` | guarded: `name`, `line1`, `line2`, `city`, `region`, `postcode`, `country`, `phone`; `default_ship`, `default_bill` | index `[:customer_id]` | removed on erase |
| `CustomerNote` | `text`, `author_id` | | staff only |
| `CustomerEvent` | `kind`, `facts` (ids, counts and amounts, never a word of the buyer), `actor_id` | index `[:customer_id, :inserted_at]` | insert only; never holds a value of the buyer |
| `Consent` | `kind` (`email`, `sms`), `agreed`, `source`, `at`, `text_shown`, `withdrawn_at`, `withdrawn_source` | unique `[:customer_id, :kind]` | the only thing a reminder or a campaign asks |
| `Segment` | `name`, `note`, `conditions` (guarded list of at most three: `field`, `op`, `value`; all of them hold) | unique `[:site_id, :name]` | Log. Conditions compile to an Ash filter over `Customer` and its aggregates; fields of a plugin join on `commerce:segments:fields` |
| `SegmentMember` | `segment_id`, `customer_id`, `since` | unique pair | kept by a job so `commerce:segment:joined` and `left` can fire; the live count on the page is the filter itself |
| `StoreCredit` | `amount_minor` (signed), `currency`, `kind` (`refund`, `by_hand`, `spent`, `expired`, `moved`), `source`, `reason`, `order_id`, `refund_id`, `actor_id`, `balance_after_minor` | index `[:customer_id, :inserted_at]`; unique `[:order_id] where kind == :spent`; unique `[:refund_id]` | a ledger: insert only. The balance is the sum, and a spend checks it under a row lock on the customer (ADR 0023) |
| `PrivacyRequest` | `kind` (`send_data`, `erase`), `state` SM (`asked`, `running`, `done`, `failed`), `asked_by`, `done_at`, `file_key` | index `[:site_id, :inserted_at]` | section 16 |
| `Discount` | `name`, `kind` (text: `percent`, `amount`, `free_delivery`, `buy_x_get_y`, or a plugin's), `percent`, `amount_minor`, `buy_count`, `get_count`, `data` (a plugin's own settings), `currency`, `automatic`, `cart_from_minor`, `limit_total`, `once_per_customer`, `first_order_only`, `together` (`none`, `delivery`, `any`), `segment_id`, `product_ids`, `collection_ids`, `starts_on`, `ends_on`, `starts_at`, `ends_at`, `status` (`draft`, `on`, `paused`), `uses_count`, `removed_at` | | Log. `state` is worked out (ADR 0028) |
| `DiscountCode` | `code` (stored upper case), `batch`, `uses_count`, `limit`, `retired_at` | unique `[:site_id, :code]` where not retired | 500 codes are one bulk create |
| `DiscountUse` | `order_id`, `discount_id`, `code_id`, `customer_id`, `amount_minor`, `day` | unique `[:order_id, :discount_id]`; unique `[:code_id, :order_id]` | written in the place transaction; a single-use code is taken by an atomic update of `uses_count` with `uses_count < limit` in the filter |

### numbers, mail, custom, extend, io

| Resource | Attributes | Notes |
|---|---|---|
| `Numbers.DayTotal` | `day` (in the store's time zone), `currency`, `orders`, `sales_minor`, `items_minor`, `discount_minor`, `delivery_minor`, `tax_minor`, `refunds_minor`, `units`, `new_customers`, `carts_started`, `carts_left`, `carts_won`, `returns_asked`, `visits`, `product_views` | unique `[:site_id, :day, :currency]`. Moved by atomic increments (section 9) |
| `Numbers.HourTotal` | `hour`, `orders`, `sales_minor` | unique `[:site_id, :hour]`; kept 14 days |
| `Numbers.ReportSchedule` | `saved_view_id`, `every` (`day`, `week`, `month`), `at_hour`, `to` (user ids and emails), `format`, `last_sent_at`, `on` | an AshOban trigger sends it |
| `Storefront.SearchTerm` | `term`, `day`, `count`, `found` | unique `[:site_id, :term, :day]`; "words that found nothing" |
| `Storefront.VisitDay` | `day`, `country`, `currency`, `count` | unique tuple; no visitor is stored |
| `Mail.EmailTemplate` | `email` (a catalogue key), `language`, `language_group_id`, `subject`, `heading`, `text`, `on` | unique `[:site_id, :email, :language]`; a missing row means the built-in text |
| `Custom.CustomField` | `record` (`product`, `variant`, `order`, `customer`, `collection`, or a record type key), `key`, `name`, `kind` (text: `text`, `number`, `money`, `date`, `choice`, `switch`, `record`, or a plugin's), `choices`, `places`, `needed`, `translated`, `position`, `plugin_key`, `archived_at` | unique `[:site_id, :record, :key]`. Values live in the record's `custom` map and are checked by a shared change `Custom.Changes.CheckFields` |
| `Custom.RecordType` | `key`, `name`, `archived_at` | unique `[:site_id, :key]` |
| `Custom.Record` | `record_type_id`, `name`, `custom` | the reusable records |
| `Custom.Rule` | `name`, `when` (an event name), `conditions` (guarded list), `actions` (guarded list of `kind`, `settings`), `on`, `runs_count`, `last_run_at`, `archived_at` | Log. Section 8 |
| `Extend.ApiKey` | `name`, `key_hash`, `last4`, `rights` (permission names under `admin:api:commerce:`), `made_by`, `last_used_at`, `ends_at`, `revoked_at` | unique `[:key_hash]`. The key is shown once and only its hash is kept |
| `Extend.Webhook` | `url`, `events`, `secret` (sealed as the core seals a `:secret` setting), `on` | |
| `Extend.WebhookDelivery` | `event`, `payload_ref` (record type and id, never the body), `state` (`waiting`, `sent`, `lost`), `status_code`, `tries`, `next_try_at`, `took_ms` | index `[:webhook_id, :inserted_at]`; kept 30 days |
| `Extend.PluginDay` | `plugin_key`, `day`, `runs`, `failures`, `total_ms`, `checkout_ms` | unique tuple; written from `PluginRun` telemetry by a flush job |
| `Io.Run` | `kind` (`import`, `export`), `what` (a record key), `format`, `source`, `state` SM (`queued`, `checking`, `running`, `done`, `failed`, `cancelled`), `dry_run`, `options` (guarded), `total`, `done_count`, `problems` (list of row and sentence), `file_key`, `actor_id` | Log. One AshOban trigger runs it as the person who started it (`AshOban.ActorPersister`) |

### Lifecycles

AshStateMachine for a record whose states are fixed: `Cart`, `Batch`, `Refund`, `Shipment`, `Return`,
`PrivacyRequest`, `Io.Run`. Its refusal is reworded through `MishkaGervaz.Errors.translate_error/2`
into a sentence of the page. The order flow is not a state machine (ADR 0008): `Order.step_key`
points at a `FlowStep` row, and `:move_step` checks the move against the store's rows, asks
`commerce:order:before_step`, writes an `OrderEvent` and tells `commerce:order:step_done`.

## 5. Money and rounding

- Stored as integer minor units with the currency beside it (`price_minor`, `currency`). Never a
  float, never a Decimal column (ADR 0004).
- `MishkaCommerce.Money` is the only place that knows digits per currency (from ex_money's currency
  data, which mishka_pay already brings): `new/2`, `add/2`, `times/2`, `percent/2`, `allocate/2`,
  `to_pay/1` (to `%Money{}` through `MishkaPay.Money.from_minor/2`), `from_pay/1`
  (`MishkaPay.Money.to_minor/1`), `format/2` (through `MishkaCmsCore.Localized.number/2` with
  `currency:`), `convert/3`.
- Rounding is half up, once, at the end of a line. A discount or a delivery price spread over lines
  uses `allocate/2` (largest remainder), so the parts always add up to the whole.
- A cart and an order are one currency: the store's. A shown currency (#39) is display only:
  `convert/3` with the store's typed rate, and the page says so. In All stores a master sees sums in
  the first store's currency "at today's rate", from the same typed rates.
- **The pricing pipeline** is one pure module, `MishkaCommerce.Carts.Pricing.price/2`, used by the
  cart block, the checkout, New order, Change this order, "Try a cart" (#42) and the discount preview
  (#52). Steps in order: lines at their unit price; automatic discounts and the code
  (`Offers.Apply.apply/2`); delivery (`Delivery.Rates.quote/2`); tax (`Pay.Tax.calculate/2`); store
  credit; total. It returns a guarded `Carts.Snapshot`: lines, each amount, the delivery choices, the
  tax lines, what stopped it (a sentence), and a hash of its inputs.
- **Tax** comes from the provider's tax service through `MishkaPay.calculate_tax/1`, asked once per
  input hash and kept on the cart's snapshot. Before it, `commerce:tax:before_calculate` may answer
  instead (a plugin's tax service from `commerce:tax:services`). A store with no tax service (PayPal
  or offline only) has tax off and the Tax page says why in plain words. Commerce computes no rate
  itself.
- The amount a provider is asked for is always the snapshot's total, computed on the server. When a
  payment comes back with another amount or currency, no order is placed: the payment is on "Needs you",
  to give back (ADR 0020).

## 6. Concurrency and exactly-once rules

**The last unit (ADR 0006).** Stock is held only when a checkout starts.
1. `Carts.Cart.:start_checkout` calls `Stock.hold/3` in its transaction: one `Hold` for the cart and, for each
   line in the order of `variant_id`, an atomic update of a `StockLevel` whose filter is "there is enough". The one
   who loses gets `Stock.Short` with the variants and no number, and nothing is held.
2. What the shelf does not have and the product sells ahead raises `pre_ordered` of the Shop up to the cap. To sell
   is on the shelf minus held minus pre-ordered, so what comes in next is theirs first.
3. A hold expires after the store's setting (15 minutes by default; `Stock.extend/3` keeps it while the provider's
   session lives). The trigger `:release_expired` ends it with one compare and set on the hold's row.
4. Placing the order calls `Stock.take/3`, the same compare and set. Payment or clock, whoever changes the row first
   wins; when the clock did, `take/3` holds the units again and fails only if others took the last one. Shipping
   calls `Stock.ship/3`: the `sold` move, `on_shelf - q` and `held - q`, in one atomic update.
5. A set holds its parts, all or none. A test order holds nothing.
6. The test: two processes start a checkout for the last unit at the same instant; exactly one
   passes. It runs with `--repeat-until-failure` in the hardening wave.

**A paid checkout is one order (ADR 0007).**
- The provider's session carries `reference = Pay.Checkout.id`, the row of the attempt written before the
  provider is asked, and metadata `cart_id`, `site_id`, `key_set`. The order is settled in the same transaction by
  `Pay.settle/3` alone (ADR 0020).
- The job of `Pay.Payment` brings money to its order, tried until it is done (`Pay.Driving`). The listener on
  `mishka_pay:payment:changed` only starts it, and the buyer's return (`/commerce/checkout/return`, by `Pay.refresh/1`
  and `Pay.place_order/1`) does the same at once. All call the one module that writes orders (`Pay.Placing`), which
  runs `Orders.Order.:place_from_cart` with the attempt, whose snapshot is what was bought.
- That action is an upsert on the identity `[:site_id, :cart_id]`. Inside one transaction it locks
  the cart row, and if the cart is already `ordered` it returns the order that exists. Otherwise it
  writes the order, lines, the `DiscountUse` rows, the store credit spend, turns the holds into
  `taken`, takes the order number from `StoreProfile` by atomic update, moves the day totals, and sets
  the cart to `ordered`. After commit it tells `commerce:order:placed` and `commerce:checkout:paid`.
- The payment row is synced by mishka_pay's own upsert on `[:provider, :provider_id]`, so a repeated
  event updates the same row. Every reaction to a payment is a compare and set on
  `Order.payment_state` (`where payment_state != ^new`), so the same event twice changes nothing and
  tells nothing twice.
- The inbox stores an event once (`[:provider, :event_id]`). Our listeners answer only for a tenant
  that starts with `commerce:` (ADR 0005), so another package's payments on the same node are never
  ours.
- The test: the same signed event delivered twice, and the return arriving between them, give one
  order, one stock change, one email, one day-total move.

**Money out.** A refund never runs inside a database transaction with the provider call.
1. `Pay.Refund` is created `pending` in a transaction that also checks the amount against `Pay.figures/3` under a lock
   on the order (`Pay.refund/3` counts again under the payment's lock and refuses more than is left), and asks `commerce:refund:before_send`.
2. An AshOban trigger calls `MishkaPay.refund/1` with `reference: refund.id` (the keys answer
   `refunds: :many`). The same job retried sends the same reference, so the provider refunds once.
3. On the answer the refund becomes `sent`, the order's `refunded_minor` and `payment_state` move,
   the credit note is written, stock comes back when asked, and `commerce:refund:sent` is told.
   A refund by hand or as store credit skips step 2. A refund has no Undo.

**Other rules.**
- A counter (order number, document number, discount uses, a code's uses) moves only by an atomic
  update inside the action that needs it.
- A webhook out (`Extend.WebhookDelivery`) is at-least-once with a signed body and the delivery id as
  its idempotency header.
- An email of an order is sent through `MishkaCmsCore.Mail.deliver/2` with
  `idempotency_key: "<email key>:<record id>:<moment>"`, so a retried job mails once.
- Lock order, for every action that locks more than one row: cart, then order, then customer, then
  stock levels by `variant_id` then `location_id`, then what `Pay.settle/3` takes: the attempts of the cart by id, then the
  payments by id. So `settle/3` comes last in the transaction. A listener that would lock the other way is
  delivered after commit (`AshOban.Signals`).

## 7. Events and plugins

All names are written once, as functions of `MishkaCommerce.Events`, and each past-tense event is
answered by a function of that module. `MishkaCommerce.Hooks.Notices` gives the notices to the
installer's `Discovery`, whose list Mishka Automation offers as what a workflow starts on.

There are three kinds of name (ADR 0001):

| Kind | Shape | How it runs | Example |
|---|---|---|---|
| A **place** on a page | `commerce:<page>:<place>` | drawn through the core's `PageParts` on `"dashboard:page_parts"`. `Events.place/1` maps the name to a page key, a part kind and an area: `commerce:order:side` is page `"commerce.order"`, kind `:panel`, area `"side"` | `commerce:order:side` |
| A **list** a plugin adds to | `commerce:<area>:<things>` | a plugin kind: a contract module, read through `MishkaCommerce.Plugins.all/2` | `commerce:shipping:rates` |
| A **question** | `commerce:<record>:before_<verb>` | `PluginRun.ask/4`; the answer is read; fail closed | `commerce:order:before_place` |
| A **notice** | past tense | `PluginRun.tell/3` after commit; nothing is read | `commerce:order:paid` |

### PluginRun

`MishkaCommerce.PluginRun` is the only way a `commerce:*` event runs.

- Both walk the plugins the installer has started on the event (`Plugins.running/1`), in its order,
  without those the store switched off, settled once as the event starts (`Plugins.on?/2`). They do not
  use `Hook.call/3`: it cannot run a part of an event's plugins, lets a later plugin take back a
  refusal, and logs an exception's message, which can hold the payload.
- `ask(event, payload, site_id, opts)` answers `{:ok, payload}` or `{:refuse, sentence}`, inside a time
  limit (`limit:`, 2 seconds by default). The first refusal ends the walk, whatever form it has. A
  raise, a wrong reply, an exit, a time-out and "cannot run" are all a refusal with a translated
  sentence that names the plugin. Of an answer only the keys `Events.changes/1` lists for the question
  are taken; the caller checks them as it checks a form's.
- `tell(event, payload, site_id)`: runs after commit, never in the caller's transaction, never under
  a limit the caller waits on. A failure is logged, counted and shown on the plugin's page; it never
  undoes what happened, and never keeps the notice from the next plugin.
- What failed is written down by `MishkaCommerce.Failure` alone: the error's name and where, never a
  message, a reason or an argument, which can hold a buyer's email. The text a plugin's page shows is the
  run's `failure:` in telemetry.
- Each run emits `[:mishka_cms, :commerce_plugin, :run, :start | :stop]` with the event,
  the plugin key, the site and the outcome. `Extend.PluginDay` and the health line on Extend are
  built from that.
- Because the installer's switch is global, the per-store switch is a setting,
  `commerce.plugin.<key>.on` (default from the plugin's contract), read by `Plugins.on?/2`
  (ADR 0009). A plugin of another package that listens on a `commerce:*` event must be declared with
  a Commerce contract (below), which is what gives it a key, a label and the switch.

### Plugin kinds and their contracts

Each kind is a guarded_struct contract in `lib/mishka_commerce/plugin/<kind>.ex`, used as
`use MishkaCommerce.Plugin.<Kind>, key: ..., label: ..., summary: ...`, built the way Mishka
Automation builds its 25 kinds (`automation:lib/mishka_automation/plugins.ex:15-41`). The `use`
makes the module a hook on the kind's event. `Plugins.all(kind, site_id)` lists the ones that are
running and on for the store; nothing calls a plugin to discover it. Every kind has a contract case
in the test kit.

| Kind | Event | A plugin gives | Contract case |
|---|---|---|---|
| `ProductKind` | `commerce:product_edit:kinds` | section "Product kinds" below | `ProductKindCase` |
| `CollectionRule` | `commerce:collections:rules` | a field, its ops, an Ash filter builder | `CollectionRuleCase` |
| `Rate` | `commerce:shipping:rates` | a settings shape, `quote/2` (cart facts to price and days) | `RateCase` |
| `Carrier` | `commerce:shipping:carriers` and `commerce:fulfilment:carriers` | `buy_label/2`, `track/1`, `void_label/1`, services, a settings shape | `CarrierCase` |
| `ReturnReason`, `ReturnWay` | `commerce:returns:reasons`, `commerce:returns:ways` | a key, a label, what it needs | `ReturnKindCase` |
| `DiscountKind` | `commerce:discount:kinds` (the page name `commerce:discounts:kinds` is the same list) | a settings shape, `apply/2` on a priced cart | `DiscountKindCase` |
| `SegmentField` | `commerce:segments:fields` | a field, its ops, a filter builder | `SegmentFieldCase` |
| `OrderDocument` | `commerce:order:documents` | `of/2`: the papers of an order that are there | `OrderDocumentCase` |
| `FlowStepKind` | `commerce:order:steps` | a step key, a label, `ready?/1`, `enter/1`, what the buyer sees | `FlowStepCase` |
| `TaxService` | `commerce:tax:services` | `calculate/1`, `record/2` | `TaxServiceCase` |
| `PayWay` | `commerce:provider:methods`, `commerce:payments:providers` | labels and help for a provider's methods; never provider code | `PayWayCase` |
| `Feed` | `commerce:storefront:feeds` | a format key, `render/2` | `FeedCase` |
| `SearchSource` | `commerce:storefront:search` | fields to search, synonyms | `SearchCase` |
| `Tag` | `commerce:storefront:tags` | a snippet, fired only after the visitor agreed | `TagCase` |
| `PolicyPage` | `commerce:storefront:policies` | a starter text | `PolicyCase` |
| `Market` | `commerce:languages:markets` | `rates/2`: what one unit of the store's currency is in others | `MarketCase` |
| `Texts` | `commerce:languages:texts` | `counts/2` and `missing/3`: what of an area is written in each language | `TextsCase` |
| `ReportKind`, `ReportSplit` | `commerce:reports:kinds`, `commerce:reports:splits` | a measure or a split over the day totals or its own read | `ReportCase` |
| `LiveEvent`, `LiveBox` | `commerce:live:events`, `commerce:live:boxes` | a line of the stream, a box of the map | `LiveCase` |
| `EmailChannel` | `commerce:emails:channels` | another way to send an email of the store | `ChannelCase` |
| `FieldKind`, `FieldRecord` | `commerce:fields:kinds`, `commerce:fields:records` | a custom field type, a record that takes fields | `FieldKindCase` |
| `RulePart` | `commerce:rules:parts` | a "when", an "if" field or a "then" action | `RulePartCase` |
| `IoFormat`, `IoSource` | `commerce:io:formats`, `commerce:io:sources` | `read/2`, `write/2`; a source to bring a shop over | `IoFormatCase`, `IoSourceCase` |
| `PlanMeter` | `commerce:plan:meters` | a meter and its limit | `PlanCase` |
| `DocumentRenderer` | `commerce:order:documents` | draws a document's snapshot as a file | `RendererCase` |
| `PayoutExport` | `commerce:payouts:exports` | an export of payouts | `IoFormatCase` |

Places (PageParts) need no contract of ours: a plugin registers a part with
`use MishkaCommerce.Slot, place: "commerce:order:side"`, a thin `use` over the core's part that adds
the store switch, and proves it with the core's `MishkaCmsCore.Test.PagePartsCase`. The page keys are
`"commerce.<page>"`; the mobile places (`commerce:mobile:*`) are the same parts with `area: "mobile"`.

### Product kinds (the digital-goods contract)

A product kind decides what a line is once it is paid (ADR 0013). `physical` is built in: it has
stock, weight and a parcel. Any other kind is a `ProductKind` plugin:

| Callback | When | Must be |
|---|---|---|
| `editor_section/1` | names a guarded struct for `:product` and for `:variant`, or nil; the product editor draws its fields, the save checks them; values go to `Product.kind_data` and `Variant.kind_data` | pure |
| `needs_delivery?/1`, `tracks_stock?/1` | pricing and checkout: a cart of only such lines asks no address and no rate | pure |
| `can_sell/2` | before a line is added (`commerce:cart:before_add` runs after it); `:ok`, or `{:refuse, sentence}` for the buyer | fast, no write |
| `fulfil/2` | an order line is paid; gets the line, the order's buyer and the line id as the idempotency reference; answers `{:ok, ref}`, `{:hold, sentence}` or `{:error, sentence}` | idempotent on the line id; runs as an AshOban job, not in the place transaction |
| `revoke/3` | a line is refunded in full, the order is cancelled or a dispute is lost; how many units and the reason are passed | idempotent |
| `restore/2` | a dispute is won, or a refund is taken back by a new charge | idempotent |
| `buyer_parts/2` | the buyer's order page and the order emails: what the buyer got (a link, a key), as data the kit block and the email draw | reads only as that buyer |
| `line_state/1` | the admin's order page: the pill and one line of detail | pure read |
| `erase/2`, `export/2` | privacy: forget or hand over what it keeps for a buyer | idempotent |
| `numbers/2` | optional: units delivered, for reports | read |

Rules: a kind never takes money, sends a receipt of its own, makes a customer of its own or counts
a sale of its own; Commerce does those once. `OrderLine.fulfilment_ref` and `fulfilment_state`
(`waiting`, `done`, `held`, `revoked`, `failed`) are where the result is kept. A mixed order is
"delivered" when its physical lines are and its other lines are `done`. A partial refund of a line
calls `revoke/3` only when the store's setting says a part refund closes access. The test kit ships a
small stand-in kind, `MishkaCommerce.Test.Kinds.Voucher` (it hands out a code), and
`MishkaCommerce.Test.ProductKindCase`. Commerce names no package that implements this.

### Questions and notices

Questions (all fail closed): `commerce:product:before_publish`, `before_delete`, `before_show`;
`commerce:stock:before_move`; `commerce:cart:before_add`; `commerce:checkout:before_start`;
`commerce:order:before_place`, `before_step`, `before_change`, `before_refund`;
`commerce:refund:before_send`; `commerce:return:before_accept`; `commerce:shipment:before_label`;
`commerce:discount:before_apply`; `commerce:customer:before_merge`; `commerce:tax:before_calculate`;
`commerce:search:before_query`; `commerce:email:before_send`; `commerce:fields:before_save`;
`commerce:io:before_import`, `before_export`; `commerce:extend:before_switch_off`;
`commerce:store:before_create`, `before_pause`, `before_close`; `commerce:plan:before_change`.

Notices: `commerce:product:created`, `updated`, `published`, `deleted`; `commerce:collection:created`,
`updated`, `deleted`; `commerce:stock:moved`, `ran_low`, `came_back`; `commerce:cart:left`;
`commerce:checkout:paid`; `commerce:order:placed`, `paid`, `changed`, `step_done`, `refunded`;
`commerce:refund:sent`; `commerce:return:asked`, `received`; `commerce:shipment:moved`;
`commerce:customer:erased`; `commerce:segment:joined`, `left`; `commerce:payout:paid`, `failed`;
`commerce:store:created`, `opened`, `paused`, `closed`; `commerce:plan:changed`.
(`commerce:return:asked` is new: #22 names the trigger "a return is asked for" and no issue names
its event.)

A notice's payload is `%{<record>: record, site_id: id}` plus what changed. It never holds a key, a
card detail, or more of a buyer than the record itself does.

### One of our resources reacting to another

Inside Commerce a reaction is an Ash signal, not a hook and not an installer event (AGENTS.md rule
21): order placed moves stock holds and day totals inline (same transaction); order paid queues
fulfilment of non-physical lines, the confirmation email and webhooks out through `AshOban.Signals`
(after commit, retried); a refund sent moves totals inline and queues `revoke/3`. One signal module
per emitting area: `MishkaCommerce.Orders.Signals`, `Pay.Signals`, `Stock.Signals`, `Returns.Signals`.

## 8. Jobs, queues, rules

Queues, declared in `mix.exs` `application/0` as `env: [oban_queues: [...]]`
(`automation:mix.exs:149-158`): `commerce: 10` (default), `commerce_mail: 5`, `commerce_numbers: 2`,
`commerce_io: 2`, `commerce_hooks: 5` (webhooks out, plugin fulfilment), `commerce_pay: 5` (the
inbox and the payments: `Pay.InboxEvent` names both of its jobs itself, so mishka_pay's `mishka_pay_inbox` is not used).
The extension never starts Oban.

Every job is an AshOban trigger on the resource it works on. A trigger on a site row reads through a
system-only read action (`multitenancy :allow_global`, keyset) with `use_tenant_from_record? true`
(`docs/agents/ash.md`). A job that acts for a person keeps the actor with `AshOban.ActorPersister`.

| Trigger | On | Does |
|---|---|---|
| `:release_expired` | `Stock.Hold` | gives back holds past `expires_at` |
| `:mark_left` | `Carts.Cart` | a cart idle past the store's setting becomes `left`; tells `commerce:cart:left` |
| `:remind` | `Carts.Cart` | writes a `CartReminder` and sends it, only with `Consent` for email, at most two |
| `:send` | `Pay.Refund` | the provider call of section 6 |
| `:fulfil` | `Orders.OrderLine` | `ProductKind.fulfil/2` for a paid non-physical line |
| `:tell_back_in_stock`, `:forget` | `Stock.BackInStockRequest` | tells a buyer once when units can be sold again; deletes what is over |
| `:look` | `Stock.StockMark` | tells `commerce:stock:ran_low` and `came_back` once per crossing, not once per sale |
| `:poll` | `Delivery.Shipment` | asks the carrier plugin for tracking; no carrier, no job |
| `:rebuild` | `Numbers.DayTotal` | nightly, recomputes yesterday and today from the orders and fixes drift; logs a drift as telemetry |
| `:send` | `Numbers.ReportSchedule` | draws the report file and mails it |
| `:deliver` | `Extend.WebhookDelivery` | sends, retries with backoff, marks `lost` after the last try |
| `:refresh` | `Buyers.Segment` | keeps `SegmentMember`, tells joined and left |
| `:run` | `Io.Run`, `Buyers.PrivacyRequest` | the long runs |
| `:prune` | `OrderEvent` no; `WebhookDelivery`, `HourTotal`, `SearchTerm`, `Cart` (`deleted`, `left` past the store's keep time) | keeps tables small |

**Rules (#57).** A rule is data: `when` an event of `MishkaCommerce.Events`, `if` conditions over the
event's record, `then` a list of actions. `Custom.Rules.heard/3` is called by `PluginRun.tell/3` for
every notice, reads the store's rules for that event from an ETS cache keyed by site (filled on
write, so the hot path reads no table), and queues one job per matching rule. Built-in "then"
actions: send a notice through `Notify.deliver/2`, send an email of the store, tag a customer, hold
an order, and, where Mishka Automation is usable, send it a signal. A rule never runs inside the
transaction of the thing it heard, and a rule cannot start itself (a depth of 1 is passed along).

## 9. Numbers

One rule: a number is computed in one place and read from there by every page (#3 rule 2, #13).

- `MishkaCommerce.Numbers` is the only module a page, a widget, the bell, the menu count or a report
  calls: `today/1`, `range/3`, `series/4`, `lanes/1`, `needs/1`, `shared/1` (the set-up counts
  `zones`, `rates`, `provs`, `ways`, `langs`, `flow_steps`, `rules_on`, `plugs`, `plugs_on`), each
  with a master form that takes many sites and returns one grouped read.
- **Money numbers come from `DayTotal`**, moved by atomic increments in the same transaction as the
  thing they count (place, paid, refund, change), through an inline signal. So "sales today" is exact
  the moment the order commits, on every page. The nightly rebuild only repairs (ADR 0011).
- A test order moves no total. An import with `channel: :import` moves totals only when the run asks
  for it.
- "Sales" everywhere means paid orders, net of discounts, with delivery, without tax when the store's
  prices add tax and with it when they hold it, less refunds on the day of the refund. The one
  definition is the moduledoc of `Numbers`; a page never adds its own.
- Counts by state (tabs, lanes, needs) are grouped aggregates over the live rows, one read per page,
  never one read per tab.
- The menu counts go through `MishkaCmsCore.Sidebar.Counts.put/4`, written by the same increments.
- Visits are counted by the shop itself: the `runtime:page:source` hook for a shop page bumps an ETS
  counter, and a job flushes it into `VisitDay` and `DayTotal.visits`. No cookie, no visitor row, no
  other company.

## 10. Live updates and telemetry

**PubSub.** `MishkaCommerce.Topics` names every topic; no page spells one. The ten topics of #3 exist
in two forms: `commerce:<site_id>:<area>` for a store admin and `commerce:all:<area>` for a master
on All stores. A resource publishes through `Ash.Notifier.PubSub` with the gervaz `realtime` prefix
(`commerce:order` and `created`, `updated`, `destroyed`), and the area topics carry
`{:commerce, area, moment, %{id: id, site_id: site_id}}`: ids only, so no personal data and no secret
is ever broadcast, and a listener reads the row with its own actor. A page follows through the
core's `LivePage.follow/3`, holds with `hold/1` when "Paused", and reads a burst once with
`LivePage.soon/2`.

**Telemetry.** `[:mishka_cms, :commerce_<area>, ...]`, listed in the emitting module's moduledoc, a
test attached to each. Spans: `[:commerce_checkout, :start]`, `[:commerce_order, :place]`,
`[:commerce_pay, :refund]`, `[:commerce_plugin, :run]`, `[:commerce_io, :run]`,
`[:commerce_numbers, :rebuild]`, `[:commerce_hooks, :deliver]`, `[:commerce_pricing, :price]`.
Moments: `[:commerce_stock, :held]`, `:hold_refused`, `:hold_expired`, `:crossed`,
`[:commerce_order, :held]`, `[:commerce_pay, :amount_mismatch]`, `[:commerce_pay, :foreign_event]`
(an event of another tenant was ignored), `[:commerce_plugin, :refused]`,
`[:commerce_numbers, :drift]`, `[:commerce_cart, :left]`, `[:commerce_limits, :reached]`.
Metadata: `site_id`, the record's id, the plugin key, the outcome. Never an email, an address, a
key or a body.

## 11. The admin UI

The pages look like the design in `develop/mishka_commerce_design/site` (served at
`http://localhost:4388` during the build) on real data, inside the real CMS admin frame.

**Not built, on purpose.** The dark "DESIGN VIEW" bar on top of every board (the gervaz label,
Hosting self-hosted or Mishka Cloud, Signed in as master or store admin, Plugin slots hidden or
shown) and the "Boards" button are test tools of the design. In the product, hosting comes from the
real install (`Limits.cloud?/0`), the role from the signed-in user, and the slots from the installed
plugins. A builder still opens each board in every one of those states, to learn what the page shows
in each real case, and the compare check walks the same states with real accounts.

**Where a shared piece differs from the design, do as Mishka Automation does.** The store switch is
the core's `MishkaCmsCore.Layouts.SiteSwitcher`, drawn only for a master with two or more sites. No
page draws a second one and no drop-down repeats a master badge. A settings page that works on one
store while All stores is picked uses the "Settings for" pick and writes through `AdminSite.keep/2`,
as `automation:lib/mishka_automation_web/settings/` does.

### Shared pieces, defined once

| Piece | Module | What it is |
|---|---|---|
| UI adapter | `MishkaCommerceWeb.UIAdapter` | `use MishkaGervaz.Behaviours.UIAdapter, fallback: MishkaCmsCoreWeb.UIAdapters.Admin`; overrides only where the design differs. Every resource's `presentation` names it |
| Tones and words | `MishkaCommerceWeb.Design` | the colour tones, icons, and the one set of pill words per record kind (payment, delivery, line, return, shipment, cart, product, discount, plugin, store) |
| Components | `MishkaCommerceWeb.Components` | `page_head/1`, `action_bar/1`, `card/1`, `block/1`, `facts/1`, `stat_tile/1`, `head_cards/1`, `pill/1`, `state_pill/1`, `chip/1`, `money/1`, `store_label/1`, `banner/1`, `steps_strip/1`, `timeline/1`, `spark/1`, `bars/1`, `line_chart/1`, `meter/1`, `list_state/1` (skeleton, empty with its one action, nothing found with "clear filters", error), `drawer_section/1`, `toggle_row/1`, `choice_cards/1` |
| Shared page parts | `MishkaCommerceWeb.Shared.SavedViews`, `.IoButton` and `.IoForm`, `.AskButton`, `.LiveSwitch`, `.StorePick` | LiveComponents every list uses; each exists once (#3 "Done when") |
| Places | `MishkaCommerceWeb.Slots.place/1` | draws the parts of a place by name through `PageParts.all/3`; draws nothing when none |
| A form in a window | `MishkaCommerceWeb.Shared.FormWindow` | opens a form in the design's window, read afresh each time; Cancel and Save in its foot, closed on save, the focus back on the button that opened it |
| Two people, one record | `MishkaCommerce.Resources.Fragments.EditedByPeople` with `FormTemplates.Meanwhile` | Ash's optimistic lock on a `version` attribute; a save that lost says so next to Save, with the other person's value |
| Secrets | `MishkaCommerce.Helpers.Secret`, `Resources.Changes.SealSecrets` | which fields of a settings struct are secret, sealed on save, never sent back to a browser |
| Who sees which field | `MishkaCommerceWeb.FormTemplates.Gates` | every gate of a form in one place, for each form template and the Review step |
| Numbers and time zones in words | `MishkaCommerce.Helpers.TypedNumber`, `.TimeZones` | a number as people type it in their language; "Eastern Time, New York" |
| Store field | `MishkaCommerce.Helpers.StoreField`, `Helpers.FormStore` | the site field of a form: `field :site_id, :relation`, `mode :search`, `show_on :create`, shown to a master on All stores, handed and read-only when a store is picked, absent for a store admin (`automation:lib/mishka_automation/__helpers/site_field.ex`) |
| Record page | the core's `RecordPage.frame/1`, `not_here/1` | every "One ..." page; its blocks are page parts, so a later area adds a block without touching the page file |
| Drawer, confirm | the core's `Windows.drawer/1`, `Ask.ask/5` | every form in a drawer; a final action's confirm says "This cannot be taken back." and its toast has no Undo |
| Async block | the core's `Panel.read/3` | a block that reads by itself, with "Try again" |
| Phone | `MishkaCommerceWeb.ThumbBar` | the bottom bar and the "More" sheet from the same menu list |
| Export | `MishkaCommerceWeb.Shared.IoForm` with the core's `DownloadController.route/3` | the rows the filters show or the ticked ones, through `Io.Run` |

### Every table and every form is mishka_gervaz's

Hard rule (AGENTS.md rule 6): no page of the admin holds a hand-written table, form or input. A list
of rows is a gervaz table declared in a resource's `mishka_gervaz do table ... end`; anything a
person types into is a gervaz form declared in `form ... end`. Where the stock look does not fit the
design, Commerce has its own adapter, table templates, form templates and field types, in its own
repo, learned from the sibling extensions. "Custom template" in #3's table "How each page is built"
always means one of the pieces below, never free markup.

A test, `test/mishka_commerce_web/no_hand_markup_test.exs`, reads every `.ex` and `.heex` under
`lib/mishka_commerce_web/` and fails on `<table`, `<tr`, `<form`, `<.form`, `<.simple_form`,
`<input`, `<select`, `<textarea`, `phx-submit` and `phx-change` outside `ui_adapter.ex`,
`ui_adapter/`, `templates/`, `form_templates/` and `field_types/`; inside `templates/`,
`form_templates/` and `field_types/` it still fails on `<input`, `<select` and `<textarea`, which
only the adapter may draw. A second test lists every admin route and fails when its page mounts
neither `MishkaGervaz.Table.Web.Live` nor `MishkaGervaz.Form.Web.Live` and is not on a short list of
pages that hold no rows and no fields, each with its reason.

**Rows that are not a table of ours** (plugins of the installer, providers and payouts of mishka_pay,
the stream of events, bills of the plan) are still gervaz tables: a resource on
`Ash.DataLayer.Simple` whose read takes its rows from the source, as
`automation:lib/mishka_automation/resources/hub_site_rule.ex:13,249` does. **A form over settings**
is a gervaz form on such a resource too, whose update writes through `Settings.put_as/4`, with the
fields drawn by a field type, as `automation:lib/mishka_automation_web/field_types/setting_fields.ex:24`
and its settings pages (`settings/limits.ex`, `settings/channels.ex`) do.

**The adapter.** `MishkaCommerceWeb.UIAdapter`:
`use MishkaGervaz.Behaviours.UIAdapter, fallback: MishkaCmsCoreWeb.UIAdapters.Admin, pieces: [...]`
(`gervaz:lib/mishka_gervaz/behaviours/ui_adapter.ex:11-62`; the closest example is
`automation:lib/mishka_automation_web/ui_adapter.ex:66`, with its list of what it overrides and why at
lines 22-60). It overrides only the pieces the design draws differently (the toggle row, the choice
card, the money input, the pill cell, the drawer's foot, the tab strip with counts, the filter chips)
and adds the pieces our templates and field types ask for. It is the only module that writes an
`<input>`.

**Table templates** (`lib/mishka_commerce_web/templates/`). Each is
`use MishkaCmsCoreWeb.TableTemplate` (the core's Spark DSL over
`MishkaGervaz.Table.Behaviours.Template`, callbacks at
`gervaz:lib/mishka_gervaz/table/behaviours/template.ex:144-275`), ends with
`MishkaGervaz.Table.Templates.Shared.render_overlays/1`, and uses the core's `CardChrome` for the
filter bar, selection and pagination.

| Template | Draws | Closest example to copy | Pages |
|---|---|---|---|
| `Templates.Rows` | the design's list: dense rows with a swatch, two-line cells, pills, a row menu, tabs with counts above | `automation:lib/mishka_automation_web/templates/run_rows.ex:5` | Orders (#26), Products table view (#29), Stock (#34), Returns (#46), Customers (#48), Segments (#50), Discounts (#51), Abandoned carts (#40), Payouts (#53), Custom fields (#56), Rules (#57), Developers (#60), Stores (#61), each report's table (#25) |
| `Templates.MiniRows` | a small table inside a card of a detail page: no filter bar, no page chrome, a "see all" link | `mishka_document/lib/mishka_document_web/templates/document_section.ex` | lines, payments, shipments and documents on One order (#27); variants, stock and latest orders on One product (#30); orders and addresses on One customer (#49); rates and latest parcels on One zone (#43); uses on One discount (#52); products of One collection (#33); deliveries of a webhook (#60); registrations on Tax (#37); languages and currencies (#39); bills (#63); runs of a plugin (#59) |
| `Templates.Gallery` and its cards `ProductCard`, `CollectionCard`, `ProviderCard`, `PluginCard`, `ZoneCard`, `CarrierCard`, `StoreCard` | a grid of cards; the second view of a table through `switchable_templates` | `mishka_blog/lib/mishka_blog_web/templates/post_card.ex:39`, `collection_card.ex`; `gervaz:lib/mishka_gervaz/table/templates/media_gallery.ex` | Products gallery (#29), Collections (#32), Payments (#35), Extend (#58), Shipping zones and couriers (#42), Stores cards (#61) |
| `Templates.Lanes` | the same rows grouped in columns by a field, a card moved by an action; "load more" per lane | `automation:lib/mishka_automation_web/templates/workflow_lanes.ex:27` and `workflow_board.ex`; the `"load_more_group"` event at `gervaz:lib/mishka_gervaz/table/web/events.ex:26` | Fulfilment (#44), with `Templates.Rows` as its list view |
| `Templates.GroupedList` | rows under group headings, a switch on each row | `automation:lib/mishka_automation_web/templates/channel_rows.ex` | Emails (#54), built-in rules (#57), the switches of a Settings card where they are rows (#55) |
| `Templates.Stream` | newest first, load-more, rows slide in, held when "Paused" | `automation:lib/mishka_automation_web/templates/event_log.ex:5`; `realtime ... also` in `gervaz:lib/mishka_gervaz/table/dsl/realtime.ex:136` | the stream of the Live view (#24), "What happened" on One order, One product and One customer, the stock log (#34) |
| `Templates.EditGrid` | rows whose cells are the adapter's inputs, saved by one action; the bulk edit grid and "edit in the row" | none in a sibling: built on the `Template` behaviour, each cell an adapter piece, each save the resource's update action | the bulk edit grid of Products (#29), shelf numbers and "low from" on Stock (#34), count the shelf mode (#34), the variant prices tab |
| `Templates.StepCards` | a line of cards in a kept order, moved by buttons (and by drag once gervaz has it) | `workflow_lanes.ex` for the card, `MishkaGervaz.Table.Web.Live.reorder/2` at `gervaz:lib/mishka_gervaz/table/web/live.ex:237` | Order flow (#28), the order of ways to pay (#35), a hand collection's products (#33), the menu order of collections (#32) |
| `Templates.Tracking` | rows as a vertical line of steps with a dot each | `event_log.ex` | tracking events of One shipment (#45), the steps of One return (#47) |
| phone cards | not a template of its own: every template above has its narrow drawing, and a stock table uses `responsive mobile_layout :cards` (`gervaz:lib/mishka_gervaz/table/dsl/presentation.ex:56`) | `automation:lib/mishka_automation_web/thumb_bar.ex` for the bar | #64 to #69 |

A cell the stock column types cannot draw is a column type (`MishkaGervaz.Table.Behaviours.ColumnType`,
`gervaz:lib/mishka_gervaz/table/behaviours/column_type.ex`): `Columns.Money`, `Columns.StatePill`,
`Columns.Product` (swatch and two lines), `Columns.Store` (over the core's `SiteCell`),
`Columns.Spark`. A row action with its own behaviour is an action type
(`MishkaGervaz.Table.Behaviours.ActionType`, example `core:lib/mishka_cms_core_web/table_actions/fork.ex:27`).

**Form templates** (`lib/mishka_commerce_web/form_templates/`), each a
`MishkaGervaz.Form.Behaviours.Template` (callbacks at
`gervaz:lib/mishka_gervaz/form/behaviours/template.ex:78-108`; the one existing implementation to copy
is `gervaz:lib/mishka_gervaz/form/templates/standard.ex:140`). Each draws gervaz's Standard template
inside its own frame, through `FormTemplates.Gates`. A form names one of ours, `Cards` where nothing
else fits, since only they leave out a field an Ash field policy forbids.

| Form template | Draws | Pages |
|---|---|---|
| `FormTemplates.Cards`, which in a window or a drawer has no cards | a form in a drawer, standard, tabs or wizard | every drawer form of every page; the product editor's tabs and wizard (#31); New order (#26); New store (#61); New discount (#51) |
| `FormTemplates.Split` | the form on the left, a live preview on the right that follows each change | Emails text with its preview (#54); One discount with its use chart (#52); a rate with "Try a cart" (#42) |
| `FormTemplates.Cards` | a form whose groups are cards of switches on a page, saved per card | Settings (#55), Tax (#37), Storefront switches (#38), Shipping's rules (#42), the reminder rule (#40), the return rules (#46) |
| `FormTemplates.Read` | the form's groups with values and no inputs (every field `readonly`, `gervaz:lib/mishka_gervaz/form/entities/field.ex:128`) | the facts cards of the detail pages (#27, #30, #33, #36, #43, #45, #47, #49, #59, #62) |
| `FormTemplates.Confirm` | a short form inside the core's `Ask` window: a reason, a word to type, a toggle | refund, decline a return, erase, pause a store, hand-over, a problem with a parcel |

**Field types** (`lib/mishka_commerce_web/field_types/`), each a
`MishkaGervaz.Form.Behaviours.FieldType` (`render/2` required, `validate/2`, `parse_params/2`,
`sanitize/2`, `default_ui/0`: `gervaz:lib/mishka_gervaz/form/behaviours/field_type.ex:71-127`),
used as `field :x, Module`. Each draws its inputs through adapter pieces.

| Field type | For | Closest example |
|---|---|---|
| `FieldTypes.Money` | an amount in the store's currency, parsed to minor units, with the currency's digits | `gervaz:lib/mishka_gervaz/form/types/field/` number types |
| `FieldTypes.VariantMatrix` | options and their values to the grid of variants with SKU, price, stock (#31) | `automation:lib/mishka_automation_web/field_types/limit_rows.ex:21` |
| `FieldTypes.RuleRows` | a key list of field, op, value: collection rules, segment conditions, a rule's "if" and "then", a discount's limits | gervaz `:key_list` (`gervaz:lib/mishka_gervaz/form/types/field/key_list.ex`), `limit_rows.ex:21` |
| `FieldTypes.RateSettings`, `FieldTypes.KindFields` | the fields of a `conditional_field` that follow a kind (a rate's kind, a discount's kind, a product kind's section, a custom field's kind) | `automation:lib/mishka_automation_web/field_types/setting_fields.ex:24` |
| `FieldTypes.StructFields` | a whole settings form made from a plugin's guarded_struct (#59) or a provider's credential fields (#36): one input per field, kind and limits read from the struct | `setting_fields.ex:24` |
| `FieldTypes.ChoiceCards` | choice cards with a picture and a line of help, where gervaz's `:choice_cards` lacks what the design shows | `automation:lib/mishka_automation_web/field_types/template_cards.ex:20` |
| `FieldTypes.Countries` | countries and regions of a zone, with "the rest of the world" | gervaz `:relation` in `:search_multi` mode |
| `FieldTypes.Lines` | the lines of an order being made or changed: variant search, quantity, the difference shown | gervaz `:nested` (`gervaz:lib/mishka_gervaz/form/types/field/nested.ex`) |
| `FieldTypes.Photos` | product photos in order, over the core adapter's `media:` extra | `core:lib/mishka_cms_core_web/ui_adapters/admin.ex` |
| `FieldTypes.CustomFields` | the store's custom fields of a record (#56), in the product, order and customer forms | `setting_fields.ex:24` |
| `FieldTypes.Review` | the wizard's last step: what will be saved (gervaz keeps `summary true` but draws nothing yet) | `gervaz:lib/mishka_gervaz/form/entities/step.ex` |
| `Helpers.StoreField` | the store of a form, for a master | `automation:lib/mishka_automation/__helpers/site_field.ex` |

**What is neither a table nor a form** and so is a function component of
`MishkaCommerceWeb.Components`: a chart, a stat tile, the steps strip of an order, the map of the
Live view, a meter, a banner. The Overview's cards are the core's dashboard widgets. If a card of
such a page lists rows (the live orders on the Overview, the stock watch), that list is a gervaz
table with `Templates.MiniRows`.

**#3's "custom" entries, resolved.** Overview: widgets, plus `MiniRows` for each list. Live view:
`Templates.Stream`. Reports: `Templates.Rows` per report, cards as components. One order, One
product, One customer, One provider, One zone, One shipment, One return, One cart, One plugin, One
store: the core's `RecordPage`, facts as `FormTemplates.Read`, lists as `MiniRows`, the timeline as
`Stream` or `Tracking`, every action a drawer form or a `Confirm`. Order flow: `Templates.StepCards`
and a drawer form. Stock's count mode: `Templates.EditGrid`. Payments, Extend: `Gallery` with its
card. Storefront, Settings, Languages, Shipping, Plan: `FormTemplates.Cards`, `MiniRows` and
`Gallery`. Fulfilment: `Templates.Lanes`. The test payment panel (#36): a drawer form. The phone:
the same templates, narrow.

### The public shop's forms

The rule above is about the admin. On a public page a form cannot be gervaz's today, and the
evidence is in the code (ADR 0018):

- A shop page is a CMS page whose blocks are kit components: database rows of HEEx text and helper
  functions kept as strings, compiled at run time (`priv/cms_ui_kits/*.json`). A page's styles are
  found by walking `component_name="..."` in templates; a `<.live_component module={...}>` call is
  not such an edge, so what it draws would get no CSS on a real site
  (`core:lib/mishka_cms_core/runtime/live_view_helpers.ex:373-381`).
- A gervaz form is the LiveComponent `MishkaGervaz.Form.Web.Live`, drawn by a resource's DSL through
  a UI adapter whose pieces are the admin's components and classes; the kit has its own components
  and its own Tailwind closure.
- The one existing public form of a sibling, the blog's comments and search, is written in the
  block's own template (`mishka_blog/priv/cms_ui_kits/mishka_blog.json:1191,2646`), not with gervaz.

So the cart, the checkout's address and delivery steps, the return request, the addresses and the
"tell me when it is back" box are kit blocks whose inputs are the site kit's own form components,
placed with `<.component component_name="...">`. What keeps them honest is the same as in the admin:
each form is one Ash action called with the visitor as actor, its input a guarded_struct
(`auto_wire true`), its errors worded through `MishkaGervaz.Errors.translate_error/2`, and no
validation of its own in the block. The no-hand-markup test does not read `priv/kit_src/`; a second
check there fails on an `<input>` that is not a kit component.

What gervaz lacks (section 1) is built here as these pieces, each in one module so it can be dropped
when gervaz gains the part (#19 "Until then"). No page waits on a gervaz release.

### A page

Thin: `use MishkaCmsCore.ExtensionLiveView`, `on_mount MishkaCmsCore.Accounts.AdminSite`, its gate
read from `SidebarMenu.permissions/1`, URL state through `MishkaGervaz.Table.Web.UrlSync.decode/3`,
the table as `MishkaGervaz.Table.Web.Live`, every link through `path/2`, every control with a
`data-testid` of the form `commerce-<page>-<control>`. A page authorizes in `mount` and in every
`handle_event`, and reads and writes only through the domain's code interface with the actor and
tenant.

A page that many areas add to (One order, One customer, One product, Settings, Overview) keeps a
fixed list of place names and draws parts. An area adds its block as a part in
`lib/mishka_commerce_web/parts/<area>/`, registered in the area's `plugins/0`. That is how a later
stage adds its part to an earlier page without editing it.

## 12. The public shop

How the public forms are built, and why they are not gervaz forms, is in section 11 ("The public
shop's forms") and ADR 0018.

**No public LiveView of ours.** A shop page is a CMS page made by the installer that holds kit
components. A CI test fails when `Routes.routes(:public)` holds a `:live` route.

**Kit components (shop blocks).** Sources live one folder per component in `priv/kit_src/`, and
`mix mishka_commerce.kit.build` (an Igniter-generated task, tested with `Igniter.Test`) writes
`priv/cms_ui_kits/mishka_commerce.json`, the shape `mishka_blog/priv/cms_ui_kits/mishka_blog.json`
has. Read `mishka_blog/lib/mishka_blog/kit.ex` first. Blocks, all named `commerce-<name>`:

| Group | Blocks |
|---|---|
| Browse | `product-card`, `product-grid`, `collection-list`, `collection-page`, `search-box`, `search-results`, `filters`, `currency-pick` |
| Product | `product-photos`, `product-options`, `product-price`, `buy-button`, `stock-note` (sold out, pre-order, "tell me when it is back"), `related-products`, `product-kind-part` |
| Cart and checkout | `cart-icon`, `cart`, `checkout` (address, delivery, code, credit, pay), `checkout-thanks` |
| Account | `account-orders`, `account-order` (with `buyer_parts/2` of each line), `account-addresses`, `account-returns`, `return-form`, `account-credit`, `account-privacy`, `track-parcel` |
| Store | `paused-note`, `policy-links` |

A stateful block reads through a public action as the visitor (`actor: current_user`,
`tenant: site_id`) and handles its own events, as the blog's comments block does. A list page gets
its rows once through our hook on `"runtime:page:source"` and the blocks take them from
`@page_source`; a product address with no live product answers `PageSource.missing()`, so the site's
404 shows. A block never trusts a price, a total or an id from the browser: an event carries a
variant id and a quantity, and the server prices.

**Installer-made pages** (`Provision.manifest/0`, `pages`), each with an `extra` record so links
survive a move, found with `WebRunTimeMetaDataState.path_for_record/3` as `mishka_blog/lib/mishka_blog/address.ex`
does: `/shop` (`commerce:shop`), `/shop/:slug` (`commerce:product`), `/collections` and
`/collections/:slug` (`commerce:collection`), `/search` (`commerce:search`), `/cart`
(`commerce:cart`), `/checkout` (`commerce:checkout`), `/checkout/thanks`, `/account/orders`,
`/account/orders/:number`, `/account/addresses`, `/account/returns`, `/track/:token`, and the four
policy pages. `ensure!/3` writes only what is missing and never updates a page, so the owner's edit
and a kit upgrade both stand. A page whose address is taken on the site is made under `/shop/...` and
the report says so. SEO, sitemap and share cards come from hooks on `runtime:page:seo`,
`seo:sitemap:urls` and `runtime:share_card:targets`, as the blog's.

**The guest cart and its security (ADR 0002).**
- A guest's cart is found by the **visitor key**: a random value the core keeps in the visitor's
  session and hands to a page's blocks. The core does not have it yet; it is the first core lane of
  the build order. Commerce stores only its SHA-256 (`Cart.visitor_key_hash`).
- A signed-in buyer's cart is found by `customer_id`. At sign-in the guest cart is merged into it in
  one action.
- No cart id or token is ever in an address, in page markup or in JS storage. The cart actions take
  the visitor key from the block's assigns on the server, never from the event's params.
- Cart actions are rate limited through `MishkaCmsCore.Runtime.States.RateLimitState` with keys of
  our own (visitor key hash and site), and a cart has a line cap and a quantity cap.
- `Cart.email` and `ship_to` are sensitive, stripped from every broadcast, and deleted with the cart.

**Public action routes** (`routes(:public)`, controllers, the browser pipeline with session and
CSRF; each checks `Install.Extensions.active?/2` itself, because the gate plug does not cover them):

| Route | Does |
|---|---|
| `GET /commerce/checkout/return/:provider` | reads the checkout at the provider, places the order (section 6), redirects to the thanks page |
| `GET /commerce/checkout/cancel` | back to the cart, the holds given back |
| `GET /commerce/cart/recover/:token` | a signed, single-purpose, 30-day token from a reminder email; ties the cart to this visitor's key and opens the cart page |
| `GET /commerce/documents/:token` | a signed link to an invoice or credit note file, for emails until the core's mailer takes attachments |
| `/commerce/emails/stop/:token`, `/commerce/back-in-stock/confirm/:token`, `/commerce/consent/stop/:token` | no sign-in. A `GET` leads to the page of the site (ADR 0066), which has one button; the press is a `POST` here, and is what stops or confirms, since mail scanners open links |
| `GET /commerce/feed/:format` | the product feed; cached; no personal data |

`routes(:api)`: `POST /commerce/webhooks/:provider/:tenant`, behind the extension gate, no session,
the raw body read as mishka_pay needs (`MishkaPay.Webhook`, `pay:lib/mishka_pay/webhook.ex:12-25`,
with the core's raw body reader). A wrong signature answers 400 and is listed as a
`WebhookRejection`. Signed tokens are `Phoenix.Token` with one salt per purpose and a max age; none
holds personal data.

**A paused store** takes no order: `:start_checkout` refuses, and the `paused-note` block says so on
every shop page.

## 13. Payments through mishka_pay

Commerce writes no provider code. Everything goes through `MishkaPay` functions and the kinds of
`MishkaPay.Ash.Resource`.

- **Keys.** `MishkaCommerce.Pay.Hooks.Credentials` (`use MishkaPay.Credentials`) answers only a
  tenant of the form `"commerce:<site_id>:<key_set>"` with `key_set` `test` or `live` (ADR 0005). The
  keys are core settings of type `:secret` per site, `commerce.pay.<provider>.<key_set>.<name>`,
  sealed by the core, shown only as a hint (`Settings.secret_hint/2`). It answers `refunds: :many`.
  Which set a checkout uses is the store's `commerce.pay.<provider>.mode`. Another site's tenant can
  never read a key: the site id is parsed from the tenant and is the only site read.
- **A provider's form (#36).** mishka_pay has no settings struct per provider, so the form is made
  from `MishkaPay.Credentials` with the labels and the needed fields a provider declares. That
  declaration is a small need in mishka_pay (build order); until it is released the form shows the
  shared fields with generic labels.
- **Which providers and ways show.** `MishkaPay.Provider.offered/0` and `capable/2`. A way a
  provider cannot do is not offered: with PayPal only, tax by the provider, payouts, risk and
  disputes show their plain "not with this provider" state, never a dead control.
- **Offline ways** (cash on delivery, bank transfer, pay at pickup) are a provider plugin of
  mishka_pay (ADR 0014), built there. An order paid that way is `awaiting` until a person with
  `admin:dashboard:commerce:payment` marks it paid. Until that provider is released, no offline way
  is listed.
- **Test mode.** A checkout in the test key set places a test order: marked, holding no stock, in no
  number, with no document.
- **Risk.** `Payment.risk_level` from the provider; with the store's hold rule on, a high risk places
  the order with `hold_reason: :risk`, and "release" or "cancel and refund" are the two answers.
- **Payouts and balance** are read from mishka_pay on the page and cached for a minute; nothing is
  stored. A payout that fails is found by matching `payout.failed` in the inbox event type and is put
  on "Needs you".
- **Mishka Cloud.** `Limits.cloud?/0` on: the connected account and the platform fee fields of the
  checkout (`application_fee`, `destination`) are filled from the plan. Off: none of it shows.

## 14. Settings

- Every plain switch and number is a core setting `commerce.<area>.<key>`, scope `:site`, defined in
  its area's `Area.settings/0` and registered by one hook on `"settings:register"`, gated by
  `admin:dashboard:commerce:settings`. A page reads through `Settings.get/3` and writes through
  `Settings.put_as/4`. A setting has its default, its limits and its help text in one place.
- The Settings page (#55) is our page, made of sections that are page parts
  (`PageParts.all("commerce.settings", :section, ctx)`), the way Automation's is
  (`automation:lib/mishka_automation_web/settings/index.ex:113`). Each area registers its own
  section, and `commerce:settings:sections` is that same place for a plugin.
- A setting that is a switch or a number on the card "Rules of the store" says its `group:` (`orders`, `stock`,
  `buyers`) in `Settings.define/3`; the card draws it, with its `min:`, `max:` and `unit:`, and asks for nothing
  else. A setting nothing reads is not defined.
- Every change of a setting is a row of the store's history (`Store.SettingChange`).
- The store's currency changes only while the store holds no amount: no row of any resource of Commerce with a
  value in an attribute named `<name>_minor` (`Store.Validations.NoAmounts`). A resource that keeps an amount by
  that name is counted by itself.
- A plugin's settings (#59) are a guarded_struct of the plugin; the form is made from it, and the
  values are settings `commerce.plugin.<key>.<name>`.
- A test that saves a setting clears it in `on_exit` (`FRICTION.md`).

## 15. Seeds, samples and the test kit

**Install.** `MishkaCommerce.Provision.ensure!/3` makes, once: the permissions, the kit, the pages,
the `StoreProfile`, one `Location`, the core `FlowStep` rows. Idempotent; a second run changes
nothing.

**Seeds.** One hook on `"installer:seed"` with the parts `pages` (dev and prod) and `samples`
(`envs: [:dev]`, so a production build answers `:dev_in_production`). Samples are the design's sample
world, so a page can be compared with its board number for number: three stores (Kiln and Co. in USD;
a tea store in JPY with tax in the prices; a coffee roaster in AED, right to left), from
`develop/mishka_commerce_design/kit2/data/`, exported to plain files in `lib/mishka_commerce/dev/data/`
and opened on the sites `localhost`, `site-a` and `site-b` by `MishkaCommerce.Dev.Samples`. Each area
has `MishkaCommerce.<Area>.Samples.run/1`, and every row is made through the real actions, in the order `Areas.samples/0` gives. Samples are varied:
products with one and three options, a set, a pre-order, a sold-out variant, orders in every state, a
held order, a partial refund, a return in each state, a left cart at each stage.

**The test kit**, shipped in `lib/mishka_commerce/test/` so a plugin's author uses the same one:

| Module | Gives |
|---|---|
| `MishkaCommerce.Test` | `setup!/1` for `test_helper.exs`; `store/1` (a site and its profile), `actor/2`; `plug_in/2`, `answer/3`, `hear/2`, `switch!/3`, `put!/3`, each for one store, so the test is async; `watch_telemetry/2`; `queries/1`; `stub_pay/4` (over `MishkaPay.Test`) |
| `MishkaCommerce.Test.Case` | the sandbox and the imports of a test that is a pipe |
| `MishkaCommerce.Test.World` | stores, people and things, piped: `world() \|> store(:kiln) \|> person(:packer) \|> act("...", fun)`; `story/1` says what happened. The verbs of an area (`add_to_cart`, `pay`, `move_step`) come with it, as `MishkaCommerce.Test.<Area>` |
| `MishkaCommerce.Test.Assertions` | on effects: `assert_ok/1`, `assert_refused/2`, `assert_forbidden/1`, `assert_told/3`, `refute_told/2`, `assert_announced/3`, `assert_changes/3`, `assert_unchanged/2`, `assert_job/3`, `assert_queries/3`. `assert_stock`, `assert_order`, `assert_mail` and `assert_total` come with their areas |
| `MishkaCommerce.Test.Factory` | rows through the real actions |
| `MishkaCommerce.Test.Kinds.Voucher`, `.Carriers.Fake`, `.Rates.Fake` | stand-ins for plugins, with their kinds (2.1, 4.1) |
| `MishkaCommerce.Test.PluginCase`, and one `...Case` per plugin kind over it | `use MishkaCommerce.Test.CarrierCase, plugin: Mod` runs the kind's contract |
| `MishkaCommerce.Test.TenantCase` | the tenant test: reads every resource of the domain and fails until a new one is covered |

Speed rules (the `mishka-code-design` skill, `references/testing.md`): `async: true` by default; no
sleep, no retry; Oban manual with `perform_job` or `AshOban.Test`; a time limit is set to 0 and the
test asserts the telemetry that reports the decision; no network (`Req.Test` and mishka_pay's
stand-ins); `mix test --slowest 10` in every report; a test over a second is a finding.

## 16. Privacy and erase

- Personal data lives in: `Customer`, `Address`, `Cart`, `Consent`, `BackInStockRequest`,
  `CustomerNote`, the buyer fields of `Order` (`email`, `ship_to`, `bill_to`), and the snapshot of a
  `Document`. Each such attribute is `sensitive?: true`, stripped from broadcasts by the notifier's
  `transform`, and never in telemetry, a log line or a webhook payload reference.
- These resources are not in the AshEvents log, so an erase has no history to chase (ADR 0012).
- **Send their data**: a `PrivacyRequest` job builds one file from every resource above plus what
  each `ProductKind.export/2` returns, and tells the asker through a notice with a download.
- **Erase** (final, permission `admin:dashboard:commerce:erase`, a reason asked): in one job, the
  customer's name, email, phone, tags and tax number are emptied and `erased_at` set; addresses, open
  carts, back-in-stock requests (`Stock.forget_buyer/2`) and notes are deleted; an address that was stopped is kept as its hash; on the orders the buyer fields become
  "Erased buyer" and the place is cut to country and region; documents keep their snapshot, because
  the books need it, and the page says so. Each `ProductKind.erase/2` runs. Activity gets one line
  with no erased value. `commerce:customer:erased` is told with the customer id only.
- A blocked or erased buyer cannot check out with the same email while blocked.

## 17. Mishka Automation (optional)

Commerce compiles and runs without it. Everything that names an Automation module lives in
`lib/mishka_commerce/automation/` and `lib/mishka_commerce_web/parts/automation/`, and each such
module is defined only when `Code.ensure_loaded?(MishkaAutomation)` is true at compile time
(ADR 0016). `MishkaCommerce.Automation.usable?/1` is the one question a page asks: loaded, installed
on the site, switched on (section 1). Where it answers false, no button, card, tab or setting of
Automation shows.

| Piece | How | Compile dependency |
|---|---|---|
| Triggers | every notice of section 7 is an installer event with a literal name, so a workflow can start on it. A hook on `"automation:trigger_events"` answers plain maps with the label, the fields and the id path of each | none |
| Step types | on `"automation:step_types"`: refund an order, move an order a step, hold or release an order, change stock, tag a customer, give store credit, make a discount code, send an email of the store, mark a return | yes (`MishkaAutomation.StepType`) |
| Step shelf | on `"automation:step_families"`: one shelf "Commerce" | yes |
| Templates | on `"automation:templates"`: left cart reminders, low stock to the team, a thank-you after delivery, a win-back for a segment, a review request, a late parcel alert | yes |
| Rule's "then" | `MishkaAutomation.signal/4` with the site, a name and the record's id | guarded call |
| Order flow | "Add a workflow" on a step makes a draft workflow whose trigger is `commerce:order:step_done` filtered by the step key | yes |
| MCP hub tools | on `"hub:tools"`: plain maps over our own Ash actions (read orders, products, customers, stock; the same write actions as the step types), each with `needs:` a commerce permission, so a tool can never do more than its caller may | none |
| Agent actions | on the core's `"agent:actions"` | none |
| Knowledge | on `"knowledge:sources"`: live products and the policy pages as linked sources, read through `:public_read` | none |
| AI jobs | on `"automation:model_jobs"`: `commerce.product_text`, `commerce.order_reply`, `commerce.segment_from_words`, `commerce.report_answer`, `commerce.return_reply`, `commerce.discount_idea`, `commerce.email_text`, `commerce.cart_note`, `commerce.stock_note`. The names are listed once in `MishkaCommerce.Automation.Jobs` and in the docs | yes |
| Ask Automation | `MishkaCommerce.Automation.Ask.draft/3` calls `MishkaAutomation.AI.Call.object/2` with the job, the store and a guarded_struct schema for the answer. The draft is shown in a drawer and kept only in the page; nothing changes until a person accepts it, and accepting runs the ordinary action as that person | guarded call |

A model never names a record to change, never gets a key, an email body's recipient list or a card
detail, and what it is sent is the least the job needs.

## 18. Import, export and the API

- **One form on every page** (`Shared.IoForm`): rows (all, shown, ticked), format, columns, keep the
  ids; an import always starts as a dry run that says what would change, row by row for the problems.
- Shapes are the JSON:API shapes of the resources. Formats are `IoFormat` plugins (CSV, Excel, JSON
  built in); sources are `IoSource` plugins. A run is an `Io.Run`, in Activity, with a notice and a
  download at the end.
- **JSON:API**: routes in each area's domain fragment (`json_api do routes`), as
  `mishka_blog/lib/mishka_blog.ex:26-35`. The host lists its JSON:API domains by hand today, so one
  small host change is in the build order. A request with a Commerce key is resolved by
  `Extend.ApiKey` to an actor that holds exactly the key's rights and the key's site; how the host's
  API pipeline asks an extension for that is the same small need.
- **Webhooks out**: a hook on every notice writes a `WebhookDelivery` for each webhook of the store
  that listens; the body is the JSON:API shape of the record, signed with the webhook's secret.

## 19. Plan and limits

`MishkaCommerce.Limits` is the one module a cap asks: `cloud?/0`, `plan/1`, `meters/1`,
`allowed?/2` (for example `allowed?(site_id, :product)`), `coming/1`. Self-hosted: `cloud?/0` is
false, every `allowed?/2` is true and Plan and usage shows use with no limit. The plan values are
config of the install, with the design's samples as defaults (ADR 0017). A store at a limit is told
once, where it tries the next one, and `[:commerce_limits, :reached]` fires.
