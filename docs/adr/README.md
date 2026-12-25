# Decisions

An ADR here is one decision in one short file: what the context was, what we decided and why. The
first ones were written with the plan in `docs/plan/`.

- A new one copies [adr-template.md](adr-template.md) with every heading filled; the older ones are shorter.
- The format is [ADR-FORMAT.md](../../.claude/skills/domain-modeling/ADR-FORMAT.md): a title and one to
  three sentences, more only when it helps.
- Files are numbered in order: `0001-slug.md`, `0002-slug.md`. Take the highest number and add one.
- Write one only when all three are true: it is hard to reverse, it surprises a reader without its
  context, and there was a real choice between options.
- The rules the plan already gives (#1) are not repeated here. An ADR is for a decision made while
  building.
- A decision that changes gets a new ADR; the old one says which one replaced it.
- It gets its line in the list below in the same commit. `test/mishka_commerce/agent_files_test.exs` fails on one that
  is missing and on a number used twice.

| Number | Decision | Area |
|---|---|---|
| [0001](0001-places-are-page-parts-lists-are-plugin-kinds.md) | A place on a page is a core page part; a list is a plugin kind | events |
| [0002](0002-guest-cart-by-the-core-visitor-key.md) | A guest cart is known by the core's visitor key | carts |
| [0003](0003-one-folder-per-area-and-folded-registration.md) | Each area has a folder of its own, folded into the whole | all |
| [0004](0004-money-is-integer-minor-units.md) | An amount is an integer in minor units with its currency; replaced by 0050 | money |
| [0005](0005-the-mishka-pay-tenant-names-commerce.md) | mishka_pay is called with the tenant `commerce:<site>:<key set>` | payments |
| [0006](0006-stock-is-held-at-checkout-by-an-atomic-update.md) | Stock is held at checkout alone, by an atomic update. The row that holds it: 0024 | stock |
| [0007](0007-a-paid-checkout-becomes-an-order-by-one-upsert.md) | A paid checkout becomes an order by one upsert | orders |
| [0008](0008-the-order-flow-is-rows-not-a-state-machine.md) | The order flow is rows a store and a plugin add to | orders |
| [0009](0009-the-per-store-plugin-switch-lives-in-commerce.md) | Each store switches a plugin on or off for itself | plugins |
| [0010](0010-store-profile-row-and-core-settings.md) | What a store is lives in its profile row; switches and numbers are core settings | store |
| [0011](0011-day-totals-move-in-the-orders-transaction.md) | Day totals are written in the order's transaction | numbers |
| [0012](0012-buyer-data-stays-out-of-the-event-log.md) | A buyer's data stays out of the event log | buyers |
| [0013](0013-a-product-kind-carries-fulfilment.md) | A product kind carries what happens after the sale | catalogue, plugins |
| [0014](0014-offline-payment-is-a-mishka-pay-provider.md) | Paying offline is a provider of mishka_pay | payments |
| [0015](0015-a-document-is-a-number-and-a-frozen-snapshot.md) | A document is a number and a frozen snapshot | orders |
| [0016](0016-automation-only-behind-guarded-modules.md) | Automation stands behind guarded modules | automation |
| [0017](0017-owner-questions-decided-by-default.md) | The owner's open questions have a default that is built | all |
| [0018](0018-public-shop-forms-are-kit-components.md) | Admin forms are gervaz's; a public form is a kit component | tables and forms, storefront |
| [0019](0019-a-product-is-saved-whole-and-has-an-address-a-language.md) | A product is saved whole, with one address a language | catalogue |
| [0020](0020-a-payment-settles-only-its-own-stored-attempt.md) | A payment settles only its own stored attempt, and is born with a notice | payments |
| [0021](0021-an-account-claims-a-customer-only-by-a-proven-email.md) | An account claims a customer by a proven email alone | buyers |
| [0022](0022-a-merge-moves-everything-by-a-signal.md) | A merge moves everything, by a signal | buyers |
| [0023](0023-the-balance-of-a-customer-is-the-sum-of-its-lines.md) | The credit balance is the sum of its lines | buyers |
| [0024](0024-one-row-ends-a-hold.md) | One row ends a hold | stock |
| [0025](0025-a-stop-belongs-to-the-address.md) | A stop belongs to the address | store, stock |
| [0026](0026-a-discount-is-worked-out-again-when-the-order-is-placed.md) | A discount is worked out again when the order is placed | discounts, orders |
| [0027](0027-no-count-of-strangers-refuses-a-buyer.md) | No count that strangers can fill refuses a buyer's code | discounts |
| [0028](0028-the-state-of-a-discount-is-worked-out.md) | The state of a discount is worked out, never kept | discounts |
| [0029](0029-a-segment-is-conditions-and-tells-only-who-may-see-buyers.md) | A segment is conditions, and tells nothing to who may not see buyers | buyers, discounts |
| [0030](0030-one-call-says-what-a-cart-may-choose.md) | One call says what a cart may choose, and a price nobody gave is no price | delivery, orders |
| [0031](0031-a-person-decides-and-a-job-asks-the-provider.md) | A person decides, and a job asks the provider | payments, tax |
| [0032](0032-what-is-in-a-collection-is-asked-each-time.md) | What is in a collection is asked each time, and never kept | catalogue |
| [0033](0033-an-order-takes-only-what-is-its-own.md) | An order takes only money of its own kind, and gives what is somebody's only to who is named | orders, payments, buyers |
| [0034](0034-an-order-is-what-was-bought-whole.md) | An order is what was bought, whole, and its money is counted again each time | orders, delivery |
| [0035](0035-a-step-of-the-flow-is-a-row-that-is-never-lost.md) | A step of the order flow is a row that is never lost | orders |
| [0036](0036-a-product-keeps-whether-it-is-sold-out-and-its-least-price.md) | A product keeps whether it is sold out and its least price | catalogue, stock |
| [0037](0037-a-person-changes-an-order-by-its-new-bill.md) | A person changes an order by its new bill, and its money follows | orders, payments |
| [0038](0038-an-order-keeps-how-far-it-is.md) | An order keeps how far it is, so a tab is one filter and one count | orders |
| [0039](0039-a-block-asks-one-elixir-door.md) | A block of the shop asks one Elixir door, and only draws | storefront |
| [0040](0040-an-address-holds-all-a-visitor-chose.md) | The address holds all a visitor chose, and a list works without JavaScript | storefront |
| [0041](0041-a-search-is-the-databases-own.md) | The search of the shop is full text search of PostgreSQL, and a better one is a plugin | storefront, catalogue |
| [0042](0042-a-visit-is-a-number-and-never-a-person.md) | A visit is a number of a day, and never a person | storefront |
| [0043](0043-a-feed-is-a-file-made-ahead.md) | A product feed is a file made ahead, in parts | storefront |
| [0044](0044-a-block-of-a-plugin-is-a-kind-and-falls-silent.md) | A block of a plugin is a kind, and falls silent when it is off | storefront, plugins |
| [0045](0045-who-keeps-the-storefront-may-show-its-pages.md) | Who keeps the storefront may show, stop and publish its pages | storefront, permissions |
| [0046](0046-what-a-thing-looks-like-is-worked-out-once.md) | What a product looks like is worked out in one place, and is never a name | catalogue, orders, plugins |
| [0047](0047-a-seller-may-make-an-order-without-the-tax-service.md) | A seller may make an order while the tax service does not answer | orders, pay |
| [0048](0048-a-search-reads-every-language-the-same-way.md) | A search reads every language the same way, with functions of our own in the database | storefront, catalogue |
| [0049](0049-an-option-is-named-once-and-said-in-each-language.md) | An option and its values are named once, and said in each language | catalogue, storefront, orders |
| [0050](0050-money-is-ex-moneys-stored-by-ash-money.md) | Money is ex_money's `Money`, stored by ash_money | money |
| [0051](0051-an-email-is-a-row-before-it-is-sent.md) | An email is a row before it is sent | mail, plugins |
| [0055](0055-the-list-of-plugins-is-the-installers.md) | The list of plugins is the installer's own, and a plugin is what one switch turns | extend |
| [0056](0056-the-runs-of-a-plugin-are-day-totals.md) | The runs of a plugin are day totals, and an error is kept by its name | extend |
| [0057](0057-a-plugins-settings-are-one-sealed-row.md) | What a store fills in for a plugin is one row of its own, not settings of the store | extend |
| [0058](0058-an-api-key-is-a-row-of-the-store.md) | An API key is a row of the store with rights of its own, and no user. Which rights it may have: 0081 | extend |
| [0059](0059-a-webhook-says-names-of-its-own.md) | A webhook says names of its own, and reads the record as it leaves | extend |
| [0060](0060-an-extension-brings-its-words-in-english-alone.md) | An extension brings its words in English alone | storefront, languages |
| [0065](0065-a-field-is-kept-in-its-record-and-copied-for-the-filters.md) | A custom field's value is kept in its record, and the database copies it for the filters | custom fields |
| [0066](0066-every-page-a-visitor-sees-is-a-page-of-the-site.md) | Every page a visitor sees is a page of the site | storefront, emails, cart |
| [0067](0067-a-rule-is-parts-by-name-and-a-run-is-a-row.md) | A rule is parts by name, and a run of it is a row | rules |
| [0070](0070-a-press-answers-the-whole-cart.md) | A press answers the whole cart, and the blocks of a page are handed that one answer | cart |
| [0071](0071-a-try-to-pay-is-named-by-what-is-asked.md) | A try to pay is named by the cart, the way and the sum that was seen | cart, pay, stock |
| [0072](0072-who-comes-back-from-paying-is-known-by-their-session.md) | Who comes back from paying is known by their session, not by the address | cart, pay |
| [0080](0080-what-happened-is-a-row-before-it-is-told.md) | What happened is a row before it is told outside, and all who must hear it take one door | extend, plugins |
| [0081](0081-a-key-has-no-more-rights-than-who-made-it.md) | A key has no more rights than the person who made it has now | extend |
| [0082](0082-a-call-is-signed-with-its-time.md) | A call is signed with its time, and its secret can be renewed | extend |
| [0083](0083-a-secret-is-sealed-for-its-place.md) | A secret is sealed for its place: the store, the resource and the field | all |
| [0090](0090-sales-are-money-in-less-money-out-on-its-own-day.md) | Sales are the money that came less what went back, each on its own day | numbers, orders, pages of money |
| [0100](0100-an-order-follows-its-parcels.md) | An order follows its parcels, and its pieces leave the shelf with them | delivery, orders, stock |
| [0101](0101-who-packs-reads-the-order-through-a-window-of-its-own.md) | Who packs reads the order through a window of its own | delivery, permissions |
| [0102](0102-what-a-courier-says-is-written-once.md) | What a courier says is written once, and the furthest wins | delivery, plugins |
| [0103](0103-sending-it-again-is-an-order-for-nothing.md) | Sending the items again is an order for nothing | delivery, orders |
| [0110](0110-an-import-writes-a-record-and-its-place-together.md) | An import writes a record, its count and its place in the file in one transaction | io |
| [0111](0111-a-file-is-kept-in-parts-and-opened-by-who-asked.md) | A file of a run is kept in the database in parts, and only who asked for it opens it | io |
| [0112](0112-a-cell-that-looks-like-a-formula-gets-a-mark-that-comes-off.md) | A cell that looks like a formula gets an apostrophe that comes off again | io |
| [0120](0120-a-return-is-settled-in-three-presses.md) | A return is settled in three presses | returns |
| [0121](0121-money-kept-for-store-credit-is-noted-on-its-payment.md) | Money kept for store credit is noted on its payment | returns, pay |
| [0130](0130-a-reminder-is-a-row-and-its-switch-is-the-emails.md) | A reminder of a left cart is a row, and its switch is the email's | carts, emails |
| [0131](0131-the-link-of-a-reminder-gives-a-copy-of-the-goods.md) | The link of a reminder gives a copy of the goods | carts, emails |

Take the highest number you can see on every open branch and add one.
