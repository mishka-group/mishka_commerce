Design: the menu, how pages connect, live updates, shared patterns, the phone
---
Part of #1. Every page issue points here for what the pages share.

## The rules of the design

1. **One obvious way.** A thing is done in one place, with one button, where the person already is. Simpler than the shop platforms people know, with more options: plain switches before settings pages.
2. **Every page is connected and real.** A number opens the list it counts; a row opens its record; the same number is the same on every page that shows it.
3. **A store is one site.** A master sees All stores (every list gains a store column, money is shown in one currency at today's rate) and changes one store; a store admin has one store and no store switch. Every form works for both.
4. **The CMS does what it already does.** Logs are Activity, notices are the notification centre, emails are the mailer, people and permissions are the CMS's, the Overview is made of dashboard widgets, shop pages are CMS pages in the page builder.
5. **Everything is a plugin point.** Each page says where a plugin adds a column, a filter, an action, a card or a step. A plugin that is off leaves no part on any page.
6. **Help from a model comes only from Mishka Automation**, as one button "Ask Automation" that starts a workflow and brings back a draft a person accepts. Where Automation is not on, the button is not there.
7. **Import and export on every page**, in the shapes of the API.
8. **Live.** Lists and numbers move by themselves over PubSub; one "Live / Paused" switch in the top bar holds every page still.

## The menu

One entry "Commerce" in the admin menu, two levels under it, from the `sidebar:menus` plugin. A page that is not a menu link lights the entry it belongs to.

| Entry | Under it | Count shown |
|---|---|---|
| Overview (#23) | Live view (#24), Reports (#25) | no |
| Orders (#26) | Fulfilment (#44), Returns (#46), Abandoned carts (#40) | yes: orders to ship |
| Products (#29) | Collections (#32), Stock (#34) | yes: products |
| Customers (#48) | Segments (#50) | no |
| Discounts (#51) | none | no |
| Shipping (#42) | none | no |
| Payments (#35) | Tax (#37), Payouts (#53) | no |
| Storefront (#38) | Languages and currencies (#39), Emails (#54) | no |
| Extend (#58) | Order flow (#28), Rules (#57), Custom fields (#56), Developers (#60) | no |
| Settings (#55) | Stores (#61) (master only), Plan and usage (#63) | no |

## How pages connect

| From | Press | Opens |
|---|---|---|
| Live view (#24) | a line of the stream | One order (#27) |
| Live view (#24) | a box of the map | Fulfilment (#44) |
| Reports (#25) | the link under the tax table | Tax (#37) |
| Reports (#25) | the link under the money table | Payouts (#53) |
| Overview (#23) | a row of the live orders | One order (#27) |
| Overview (#23) | the sales of today, or the money tiles | Orders (#26) |
| Overview (#23) | a line of the stock watch | Stock (#34) |
| Overview (#23) | Phone | On a phone: the day (#64) |
| On a phone: the day (#64) | Returns or Carts on the phone | On a phone: selling (#65) |
| On a phone: the day (#64) | Stock on the phone | On a phone: catalogue (#66) |
| On a phone: the day (#64) | Segments on the phone | On a phone: buyers and offers (#67) |
| On a phone: the day (#64) | More, then Shipping | On a phone: set-up (#68) |
| On a phone: the day (#64) | More, then Extend | On a phone: extend and stores (#69) |
| Fulfilment (#44) | a parcel | One shipment (#45) |
| Returns (#46) | a row | One return (#47) |
| Abandoned carts (#40) | a row | One cart (#41) |
| Orders (#26) | a row | One order (#27) |
| One order (#27) | the customer card | One customer (#49) |
| One order (#27) | a line of the items | One product (#30) |
| One order (#27) | Follow the parcel | One shipment (#45) |
| One order (#27) | the return banner | One return (#47) |
| Collections (#32) | a card | One collection (#33) |
| Stock (#34) | a variant, then Open the product | One product (#30) |
| Products (#29) | a row | One product (#30) |
| One product (#30) | Edit product | Product editor (#31) |
| One product (#30) | its orders | Orders (#26) |
| Products (#29) | New product | Product editor (#31) |
| Customers (#48) | a row | One customer (#49) |
| One customer (#49) | an order | One order (#27) |
| Discounts (#51) | a row | One discount (#52) |
| One discount (#52) | an order that used it | One order (#27) |
| Shipping (#42) | a zone | One shipping zone (#43) |
| Payouts (#53) | a payout, then the orders of these days | Orders (#26) |
| Payments (#35) | a provider card | One provider (#36) |
| Extend (#58) | a module card | One plugin (#59) |
| Stores (#61) | a row | One store (#62) |

A page opened with a choice (a filter, a tab, a record) takes it from the link, so the press goes on where it left.

## The top bar

- **Search** (`topbar:search`): orders by number, products, customers; on a Commerce page the placeholder names them.
- **Live / Paused**: shared by all pages.
- **Store switch** of the CMS for a master (`MishkaCmsCore.Accounts.AdminSite`): one store or All stores.
- **The bell** (`topbar:needs`): what needs a person (orders to ship, low stock, returns, a failed payout, a plugin update), the same list as "Needs you" on the Overview.

## How each page is built with mishka_gervaz

Table = the gervaz table as it is (columns, filters, tabs with counts, row and bulk actions, live rows; cards on a narrow screen). Form = a gervaz form in standard, tabs or wizard mode, on a page, in a drawer or as a sheet. Custom template = a template or LiveView of Commerce made of gervaz parts. Into gervaz = not in gervaz yet, asked in #19.

| Page | Shape | Parts |
|---|---|---|
| Overview (#23) | Dashboard of the CMS | **Custom template**: Cards are widgets of the CMS dashboard: arrange, hide, card library; **Custom template**: Charts are Commerce components |
| Live view (#24) | Custom live page | **Custom template**: One LiveView fed by PubSub; **Table**: The stream is a live table in load-more mode |
| Reports (#25) | Custom page, tables | **Custom template**: Report cards and charts; **Table**: Each report opens as a table; **Into gervaz**: Export, saved views |
| Orders (#26) | Table, drawer form | **Table**: Tabs with counts, filters, bulk actions, live rows; **Form**: New order: one form in a drawer; **Into gervaz**: Saved views, export |
| One order (#27) | Detail template, drawer forms | **Custom template**: Detail page with the steps and the timeline; **Form**: Refund, edit, note: forms in a drawer; **Table**: Lines and payments as small tables |
| Order flow (#28) | Custom editor | **Custom template**: The order steps as a line of cards; **Form**: One step in a drawer; **Into gervaz**: Drag to reorder |
| Products (#29) | Table or gallery | **Table**: Table and MediaGallery, switchable; **Table**: Bulk actions; **Into gervaz**: Bulk edit grid, saved views, export |
| One product (#30) | Detail template | **Custom template**: Detail page with small charts; **Table**: Variants and stock as tables |
| Product editor (#31) | Tabs form, wizard when new | **Form**: Tabs form; a wizard for a new product, each step saves a draft; **Form**: Upload, relation pickers, key list; **Custom template**: Variant matrix: a custom field type |
| Collections (#32) | Gallery table | **Table**: MediaGallery template; **Form**: New collection in a drawer |
| One collection (#33) | Form, table | **Form**: Standard form; the rules are a key list; **Table**: The products as a table; **Into gervaz**: Drag to reorder |
| Stock (#34) | Table, drawer form | **Table**: Filters and tabs; **Form**: Receive, move, adjust in a drawer; **Into gervaz**: Edit in the row; **Custom template**: Count the shelf mode |
| Payments (#35) | Card list | **Table**: MediaGallery template, one card a provider; **Custom template**: Health line on the card |
| One provider (#36) | Detail template, form | **Custom template**: Detail page: health, ways to pay, webhooks; **Form**: Keys and settings: a form made from the plugin's own settings struct; **Custom template**: Test payment panel |
| Tax (#37) | Settings form, table | **Form**: Standard form with switches; **Table**: Registrations as a table |
| Storefront (#38) | Custom page | **Custom template**: The page builder of the CMS owns the pages; this page lists and links them |
| Languages and currencies (#39) | Settings page, tables | **Custom template**: Settings page; **Table**: Languages and currencies as tables; **Form**: Add a language or a currency in a drawer |
| Abandoned carts (#40) | Table | **Table**: Filters, bulk reminder; **Custom template**: Head numbers above the table |
| One cart (#41) | Detail template | **Custom template**: Detail page; **Form**: Reminder form in a drawer |
| Shipping (#42) | Settings page, card lists | **Custom template**: Settings page; **Table**: Zones as cards with their rates inside; couriers as cards; **Form**: New zone, box, pickup place, local delivery in a drawer |
| One shipping zone (#43) | Detail template | **Custom template**: Detail page: rates, countries, latest parcels; **Form**: A rate and the name in a drawer; the rates are rows of a nested list |
| Fulfilment (#44) | Lanes template | **Custom template**: Lanes over the same live rows as the orders table; **Table**: List view is the table; **Into gervaz**: A lanes template for gervaz |
| One shipment (#45) | Detail template | **Custom template**: Detail page with tracking steps; **Form**: Hand-over and a problem: confirms with a reason |
| Returns (#46) | Table | **Table**: Tabs with counts, row actions; **Into gervaz**: Saved views, export |
| One return (#47) | Detail template | **Custom template**: Detail page with steps and photos; **Form**: Decide and refund: confirms, a decline asks for the reason |
| Customers (#48) | Table | **Table**: Filters, bulk actions; **Form**: New customer in a drawer; **Into gervaz**: Saved views, export |
| One customer (#49) | Detail template | **Custom template**: Detail page with small charts; **Table**: Orders and addresses as tables; **Form**: Edit, note, credit in a drawer |
| Segments (#50) | Table, form | **Table**: The segments; **Form**: Rules as a key list, live count |
| Discounts (#51) | Table, drawer form | **Table**: Tabs with counts; **Form**: New discount: one form, its fields follow the kind |
| One discount (#52) | Standard form | **Form**: Standard form, relation pickers; **Custom template**: Use chart at the side |
| Payouts (#53) | Table | **Table**: Payouts with filters; **Custom template**: Balance cards above the table; **Into gervaz**: Export |
| Emails (#54) | Grouped list, form | **Table**: The emails as a grouped list with a switch each; **Form**: Text form with a live preview at the side |
| Settings (#55) | Settings page of cards | **Custom template**: Cards of switches by area (orders, stock, buyers); **Form**: Small forms in a drawer, one store at a time |
| Custom fields (#56) | Table, drawer form | **Table**: Fields by record; **Form**: One field in a drawer, choice cards for its type |
| Rules (#57) | Table, form | **Table**: The rules; **Form**: When and then as key lists |
| Extend (#58) | Card list | **Table**: MediaGallery template over the plugins of mishka_installer; **Custom template**: Health and slot lines |
| One plugin (#59) | Detail template, form | **Custom template**: Detail page; **Form**: Settings form made from the plugin's own settings struct |
| Developers (#60) | Sections of tables | **Table**: Keys, webhooks, deliveries; **Form**: New key and webhook in a drawer |
| Stores (#61) | Table, wizard form | **Table**: Table or cards; **Form**: New store: wizard |
| One store (#62) | Detail template | **Custom template**: Detail page with the set-up steps; **Form**: Pause and close ask for a reason; the store is edited in Settings |
| Plan and usage (#63) | Custom page | **Custom template**: Plan cards and use meters; **Table**: Bills as a table |
| On a phone: the day (#64) | Same pages, narrow | **Table**: Every list is the table in its card shape; **Form**: Forms open as sheets; **Custom template**: Phone frame, bottom bar |
| On a phone: selling (#65) | Same pages, narrow | **Table**: Lists as cards; **Custom template**: Live and lanes templates, narrow; **Form**: Decide a return as a sheet |
| On a phone: catalogue (#66) | Same pages, narrow | **Table**: Lists as cards; **Form**: New product: wizard as a sheet; **Custom template**: Camera and scan fields |
| On a phone: buyers and offers (#67) | Same pages, narrow | **Table**: Lists as cards; **Form**: New code: one sheet |
| On a phone: set-up (#68) | Same pages, narrow | **Form**: Settings forms as sheets; **Table**: Lists as cards |
| On a phone: extend and stores (#69) | Same pages, narrow | **Table**: Lists as cards; **Custom template**: Flow shown as steps; **Form**: Plugin settings as a sheet |

## Shared patterns

- **A form** opens as a drawer over the page; a long one is a wizard or has tabs. Required fields are marked, every field has its limit and its plain error, the save button is named by what it does. Leaving a changed form asks first. In All stores a form that makes something starts with the store.
- **A confirm** for what cannot be taken back asks for a reason where the reason matters (refund, block, erase, pause a store).
- **A toast** after every change, with Undo where the change can be taken back; a long run says it is in Activity and that the notification centre will tell.
- **States**: loading as a skeleton, empty with the one action that fills it, "nothing found" with a way to clear the filters, an error as a short sentence a person can act on.
- **Status pills** use one set of words per record kind on every page.
- **Saved views** above the tabs of a list: a few ready ones, and "Save this view" for the filters set now, for oneself or for every admin of the store.
- **Import / Export** in the action bar of every page: one form (rows, format, columns, keep the ids; import with a dry run). Products and Stores also bring a whole shop over from another platform through the same form (a source, a dry run, then a run in the background that Activity follows).
- **Ask Automation** in the action bar where a model can help (Overview, Reports, product, order, return, customer, segments, discount, emails, carts, stock).
- **Money** is written with the store's currency; in All stores in one currency at today's rate, and said so.
- **Right to left**: a store in a right-to-left language shows its own texts right to left; the admin layout stays as the CMS has it.

## Live updates

| Topic | Sent when | Pages that listen |
|---|---|---|
| `commerce:<store>:orders` | an order is placed, paid, moved a step, changed, refunded | Overview, Live view, Orders, One order, Fulfilment, the bell |
| `commerce:<store>:products` | a product is published, hidden, changed in price or type; a collection changes | Products, One product, Collections, One collection, Storefront |
| `commerce:<store>:stock` | stock moves, a batch is received, a variant runs low or sells out | Stock, Products, One product, Overview, Live view |
| `commerce:<store>:carts` | a cart is started, left, reminded, won back | Abandoned carts, One cart, Live view |
| `commerce:<store>:returns` | a return is asked for, decided, received, refunded | Returns, One return, One order, the bell |
| `commerce:<store>:payments` | a payment succeeds or fails, a payout moves, a provider's health changes | Payments, One provider, Payouts, Live view |
| `commerce:<store>:plugins` | a plugin is switched, updated, or fails | Extend, One plugin, every page that shows its part |
| `commerce:<store>:customers` | a customer is made, changed, merged, erased; store credit moves | Customers, One customer, Segments |
| `commerce:<store>:store` | a store is made ready, paused, opened, closed; a plan limit is near | Stores, One store, Plan and usage |
| `commerce:<store>:deliveries` | a webhook delivery is sent, fails, is sent again | Developers |

## Plugin points drawn on the pages

92 points, each an event of mishka_installer a plugin answers to add its piece. The pictures of a page show them outlined.

Names follow one rule: `commerce:<page>:<place>` is a place on a page a plugin fills (below); `commerce:<record>:before_<verb>` runs before Commerce does something and its answer is read (a plugin may change it or stop it with a reason); a past tense (`commerce:order:placed`) tells what happened and nothing is read back. Every name is written once in `MishkaCommerce.Events`.

| Page | Points |
|---|---|
| Overview (#23) | `commerce:overview:cards`, `commerce:overview:needs` |
| Live view (#24) | `commerce:live:boxes`, `commerce:live:events` |
| Orders (#26) | `commerce:orders:filters`, `commerce:orders:bulk_actions`, `commerce:orders:columns` |
| One order (#27) | `commerce:order:actions`, `commerce:order:steps`, `commerce:order:main`, `commerce:order:timeline`, `commerce:order:documents`, `commerce:order:side`, `commerce:order:risk` |
| Products (#29) | `commerce:products:filters`, `commerce:io:sources`, `commerce:products:grid_columns`, `commerce:products:columns` |
| One product (#30) | `commerce:product:actions`, `commerce:product:main`, `commerce:product:timeline`, `commerce:product:side` |
| Product editor (#31) | `commerce:product_edit:set`, `commerce:product_edit:sections`, `commerce:product_edit:related`, `commerce:product_edit:sold_out`, `commerce:product_edit:kinds` |
| Collections (#32) | `commerce:collections:rules` |
| One collection (#33) | `commerce:collection:side` |
| Stock (#34) | `commerce:stock:filters`, `commerce:stock:locations` |
| Fulfilment (#44) | `commerce:order:steps`, `commerce:fulfilment:carriers` |
| One shipment (#45) | `commerce:shipment:actions`, `commerce:shipment:side` |
| Returns (#46) | `commerce:returns:reasons`, `commerce:returns:ways`, `commerce:returns:filters` |
| One return (#47) | `commerce:return:actions`, `commerce:return:money`, `commerce:return:side` |
| Abandoned carts (#40) | `commerce:carts:recovery` |
| One cart (#41) | `commerce:cart:actions`, `commerce:cart:side` |
| Customers (#48) | `commerce:customers:groups` |
| One customer (#49) | `commerce:customer:actions`, `commerce:customer:credit`, `commerce:customer:timeline`, `commerce:customer:side` |
| Discounts (#51) | `commerce:discounts:kinds` |
| One discount (#52) | `commerce:discount:actions`, `commerce:discount:side` |
| Shipping (#42) | `commerce:shipping:rates`, `commerce:shipping:pickup`, `commerce:shipping:local`, `commerce:shipping:carriers` |
| One shipping zone (#43) | `commerce:zone:side` |
| Payments (#35) | `commerce:payments:providers` |
| One provider (#36) | `commerce:provider:methods`, `commerce:provider:side` |
| Tax (#37) | `commerce:tax:services`, `commerce:tax:buyers` |
| Payouts (#53) | `commerce:payouts:exports` |
| Storefront (#38) | `commerce:storefront:policies`, `commerce:storefront:search`, `commerce:storefront:blocks`, `commerce:storefront:feeds`, `commerce:storefront:tags` |
| Languages and currencies (#39) | `commerce:languages:markets` |
| Emails (#54) | `commerce:emails:campaigns`, `commerce:emails:channels` |
| Settings (#55) | `commerce:settings:sections` |
| Extend (#58) | `commerce:extend:cards` |
| One plugin (#59) | `commerce:module:side` |
| Order flow (#28) | `commerce:order:steps` |
| Rules (#57) | `commerce:rules:parts` |
| Custom fields (#56) | `commerce:fields:records`, `commerce:fields:kinds` |
| Developers (#60) | `commerce:developers:tools` |
| Segments (#50) | `commerce:segments:fields` |
| Stores (#61) | `commerce:stores:columns` |
| One store (#62) | `commerce:store:cards` |
| Plan and usage (#63) | `commerce:plan:meters` |
| On a phone: the day (#64) | `commerce:mobile:tabs` |
| On a phone: selling (#65) | `commerce:mobile:return`, `commerce:mobile:cart` |
| On a phone: catalogue (#66) | `commerce:mobile:product` |
| On a phone: buyers and offers (#67) | `commerce:mobile:customer`, `commerce:mobile:discount` |
| On a phone: set-up (#68) | `commerce:mobile:couriers`, `commerce:mobile:providers` |
| On a phone: extend and stores (#69) | `commerce:mobile:plugin` |
| Reports (#25) | `commerce:reports:splits`, `commerce:reports:kinds` |

## The phone

The same admin on a narrow screen, not another app: a bottom bar (Overview, Orders, Products, Customers, More), a two-level "More" sheet from the same menu, tables as cards, filters as chips, forms as sheets, one wide action at the thumb. The six phone pages: On a phone: the day (#64), On a phone: selling (#65), On a phone: catalogue (#66), On a phone: buyers and offers (#67), On a phone: set-up (#68), On a phone: extend and stores (#69).

## Done when
- [ ] The menu, the top bar parts, the saved views, the import and export form and the "Ask Automation" button exist once and every page uses them.
- [ ] A browser test walks every row of "How pages connect".
- [ ] A switched-off plugin leaves no part on any page.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
