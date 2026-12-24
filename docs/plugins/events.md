# Every name a plugin can join

All of `MishkaCommerce.Events`, each once, in the words the pages Extend and Developers use. "Now" is what Commerce asks, tells, reads or draws
already. The payload of each is in [the usage rules](../../usage-rules/events.md). `test/mishka_commerce/plugin_docs_test.exs` holds this page against
the code.

## Questions: you may stop it

You answer before it happens. A plugin that fails, or is too slow, refuses. The contract is [question](question.md).

| Name | Status | When | You may change |
|---|---|---|---|
| `commerce:product:before_publish` | now | Before a product goes live | nothing |
| `commerce:product:before_delete` | now | Before a product is deleted | nothing |
| `commerce:product:before_show` | now | Before a visitor sees a product | nothing |
| `commerce:collection:before_delete` | now | Before a collection is deleted | nothing |
| `commerce:stock:before_move` | now | Before a person changes the stock | nothing |
| `commerce:cart:before_add` | now | Before something goes into a cart | `unit_price` |
| `commerce:checkout:before_start` | now | Before a checkout begins | nothing |
| `commerce:order:before_place` | now | Before an order is placed | nothing |
| `commerce:order:before_step` | now | Before an order reaches a step | nothing |
| `commerce:order:before_change` | now | Before an order is held, let go or cancelled | nothing |
| `commerce:order:before_refund` | now | Before money of an order goes back | nothing |
| `commerce:refund:before_send` | now | Before a refund is sent | nothing |
| `commerce:tax:before_calculate` | now | Before the tax is worked out | `lines` |
| `commerce:return:before_accept` | now | Before a return is accepted | nothing |
| `commerce:shipment:before_label` | now | Before a label is bought | nothing |
| `commerce:discount:before_apply` | now | Before a discount takes money off | `amount` |
| `commerce:customer:before_merge` | now | Before two buyers become one | nothing |
| `commerce:search:before_query` | now | Before the shop is searched | `query` |
| `commerce:email:before_send` | now | Before an email leaves | `subject`, `body` |
| `commerce:fields:before_save` | now | Before custom fields are saved | nothing |
| `commerce:io:before_import` | now | Before a file is imported | `rows` |
| `commerce:io:before_export` | now | Before a file is exported | `rows` |
| `commerce:extend:before_switch_off` | now | Before a plugin is turned off in a store | nothing |
| `commerce:store:before_create` | now | Before a site becomes a store | nothing |
| `commerce:store:before_pause` | now | Before a store stops selling | nothing |
| `commerce:store:before_close` | not yet | Before a store is closed | nothing |
| `commerce:plan:before_change` | not yet | Before the plan is changed | nothing |

## Notices: you hear of it

It happened. What you answer is not read. The contract is [notice](notice.md).

| Name | Status | When | A webhook hears it as |
|---|---|---|---|
| `commerce:product:created` | now | A product was made | `product.created` |
| `commerce:product:updated` | now | A product was changed | `product.updated` |
| `commerce:product:published` | now | A product went live | `product.updated` |
| `commerce:product:deleted` | now | A product was deleted | - |
| `commerce:collection:created` | now | A collection was made | - |
| `commerce:collection:updated` | now | A collection was changed | - |
| `commerce:collection:deleted` | now | A collection was deleted | - |
| `commerce:stock:moved` | now | The stock of a variant changed | `stock.changed` |
| `commerce:stock:ran_low` | now | A variant runs low or is sold out | `stock.low` |
| `commerce:stock:came_back` | now | A variant is back in stock | - |
| `commerce:stock:back_for_buyer` | now | A buyer waits to hear that it is back | - |
| `commerce:stock:confirm_buyer` | now | A buyer asked to be told when it is back | - |
| `commerce:cart:left` | now | A cart was left | `cart.left` |
| `commerce:cart:recovered` | now | A left cart became an order | `cart.recovered` |
| `commerce:checkout:paid` | now | A checkout was paid | - |
| `commerce:payment:accepted` | now | A person accepted a late payment | - |
| `commerce:order:placed` | now | An order was placed | `order.placed` |
| `commerce:order:paid` | now | An order was paid | `order.paid` |
| `commerce:order:changed` | now | An order was held, let go or cancelled | `order.cancelled` |
| `commerce:order:step_done` | now | An order reached a step | `order.step_changed`, `order.shipped`, `order.delivered` |
| `commerce:order:refunded` | now | Money of an order went back | `refund.created` |
| `commerce:refund:sent` | now | A refund was sent | - |
| `commerce:payout:paid` | not yet | A payout reached the bank | - |
| `commerce:payout:failed` | not yet | A payout failed | - |
| `commerce:return:asked` | now | A buyer asked to send something back | `return.opened` |
| `commerce:return:received` | now | A return arrived | - |
| `commerce:shipment:moved` | now | A parcel moved | - |
| `commerce:shipment:changed` | now | A parcel has another courier or number | - |
| `commerce:shipment:quiet` | now | Nothing was heard of a parcel for too long | `shipment.slow` |
| `commerce:customer:erased` | not yet | A buyer was erased | - |
| `commerce:segment:joined` | now | A buyer joined a segment | - |
| `commerce:segment:left` | now | A buyer left a segment | - |
| `commerce:store:created` | now | A store was made | - |
| `commerce:store:opened` | now | A store opened | - |
| `commerce:store:paused` | now | A store stopped selling | - |
| `commerce:store:closed` | not yet | A store was closed | - |
| `commerce:plan:changed` | not yet | The plan was changed | - |

## Lists: you add one more

| Name | Status | What you add | Contract |
|---|---|---|---|
| `commerce:order:steps` | now | A step of the order flow | [flow_step](flow_step.md) |
| `commerce:order:documents` | now | A paper of an order | [order_document](order_document.md) |
| `commerce:product_edit:kinds` | now | A kind of product | [product_kind](product_kind.md) |
| `commerce:product_edit:palettes` | now | Colours for a product without a photo | [palette](palette.md) |
| `commerce:collections:rules` | now | A rule for a collection | [collection_rule](collection_rule.md) |
| `commerce:shipping:rates` | now | A kind of delivery rate | [rate](rate.md) |
| `commerce:shipping:carriers` | now | A courier | [carrier](carrier.md) |
| `commerce:shipping:distances` | now | A way to measure a distance | [distance](distance.md) |
| `commerce:returns:reasons` | now | A reason for a return | [return_reason](return_reason.md) |
| `commerce:returns:ways` | now | A way something comes back | [return_way](return_way.md) |
| `commerce:segments:fields` | now | A field for a segment of buyers | [segment_field](segment_field.md) |
| `commerce:discount:kinds` | now | A kind of discount | [discount_kind](discount_kind.md) |
| `commerce:payments:providers` | not yet | A payment provider | - |
| `commerce:provider:methods` | now | A way to pay | [pay_way](pay_way.md) |
| `commerce:tax:services` | now | A tax service | [tax_service](tax_service.md) |
| `commerce:payouts:exports` | not yet | A file of the payouts | - |
| `commerce:overview:needs` | now | A line of Needs you | [need](need.md) |
| `commerce:storefront:policies` | now | A policy page of the shop | [policy_page](policy_page.md) |
| `commerce:storefront:search` | now | A search for the shop | [search_source](search_source.md) |
| `commerce:storefront:blocks` | now | A block for the pages of the shop | [block](block.md) |
| `commerce:storefront:feeds` | now | A product feed | [feed](feed.md) |
| `commerce:storefront:tags` | now | A script on the pages of the shop | [tag](tag.md) |
| `commerce:languages:markets` | now | A source of exchange rates | [market](market.md) |
| `commerce:languages:texts` | now | Texts to translate | [texts](texts.md) |
| `commerce:reports:kinds` | not yet | A report | - |
| `commerce:reports:splits` | not yet | A way to split a report | - |
| `commerce:live:events` | not yet | A line of the live view | - |
| `commerce:live:boxes` | not yet | A box of the live view | - |
| `commerce:emails:kinds` | now | An email the store sends | [email](email.md) |
| `commerce:emails:words` | now | A word in the text of an email | [email_word](email_word.md) |
| `commerce:emails:channels` | now | A way to write to a buyer | [email_channel](email_channel.md) |
| `commerce:fields:kinds` | now | A kind of custom field | [field_kind](field_kind.md) |
| `commerce:fields:records` | not yet | A record with custom fields | - |
| `commerce:rules:parts` | now | A part of an automatic rule | [rule_part](rule_part.md) |
| `commerce:io:formats` | now | A file format | [io_format](io_format.md) |
| `commerce:io:sources` | now | A source to import from | [io_source](io_source.md) |
| `commerce:plan:meters` | not yet | A meter of the plan | - |

## Places: you draw on a page

The contract is [slot](slot.md).

| Name | Status | What it is | Contract |
|---|---|---|---|
| `commerce:overview:cards` | now | A card on Overview | [slot](slot.md) |
| `commerce:orders:filters` | now | A filter on Orders | [slot](slot.md) |
| `commerce:orders:bulk_actions` | now | An action for the picked rows of Orders | [slot](slot.md) |
| `commerce:orders:columns` | now | A column on Orders | [slot](slot.md) |
| `commerce:order:actions` | now | A button at the top of One order | [slot](slot.md) |
| `commerce:order:main` | now | A card on One order | [slot](slot.md) |
| `commerce:order:timeline` | now | A card on One order | [slot](slot.md) |
| `commerce:order:side` | now | A card on One order | [slot](slot.md) |
| `commerce:order:risk` | now | A card on One order | [slot](slot.md) |
| `commerce:products:filters` | now | A filter on Products | [slot](slot.md) |
| `commerce:products:grid_columns` | now | A column on Products | [slot](slot.md) |
| `commerce:products:columns` | now | A column on Products | [slot](slot.md) |
| `commerce:product:actions` | now | A button at the top of Product | [slot](slot.md) |
| `commerce:product:main` | now | A card on Product | [slot](slot.md) |
| `commerce:product:timeline` | now | A card on Product | [slot](slot.md) |
| `commerce:product:side` | now | A card on Product | [slot](slot.md) |
| `commerce:product_edit:set` | now | A section of Product editor | [slot](slot.md) |
| `commerce:product_edit:sections` | now | A section of Product editor | [slot](slot.md) |
| `commerce:product_edit:related` | now | A section of Product editor | [slot](slot.md) |
| `commerce:product_edit:sold_out` | now | A section of Product editor | [slot](slot.md) |
| `commerce:collection:side` | now | A card on Collection | [slot](slot.md) |
| `commerce:stock:filters` | now | A filter on Stock | [slot](slot.md) |
| `commerce:stock:locations` | now | A card on Stock | [slot](slot.md) |
| `commerce:shipment:actions` | now | A button at the top of One shipment | [slot](slot.md) |
| `commerce:shipment:side` | now | A card on One shipment | [slot](slot.md) |
| `commerce:shipping:pickup` | now | A section of Shipping | [slot](slot.md) |
| `commerce:shipping:local` | now | A section of Shipping | [slot](slot.md) |
| `commerce:zone:side` | now | A card on One shipping zone | [slot](slot.md) |
| `commerce:returns:filters` | now | A filter on Returns | [slot](slot.md) |
| `commerce:return:actions` | now | A button at the top of One return | [slot](slot.md) |
| `commerce:return:money` | now | A card on One return | [slot](slot.md) |
| `commerce:return:side` | now | A card on One return | [slot](slot.md) |
| `commerce:carts:recovery` | now | A section of Abandoned carts | [slot](slot.md) |
| `commerce:cart:actions` | now | A button at the top of One cart | [slot](slot.md) |
| `commerce:cart:side` | now | A card on One cart | [slot](slot.md) |
| `commerce:customers:tiles` | now | A card on Customers | [slot](slot.md) |
| `commerce:customers:groups` | now | A tab on Customers | [slot](slot.md) |
| `commerce:customer:actions` | now | A button at the top of One customer | [slot](slot.md) |
| `commerce:customer:tiles` | now | A card on One customer | [slot](slot.md) |
| `commerce:customer:main` | now | A card on One customer | [slot](slot.md) |
| `commerce:customer:credit` | now | A card on One customer | [slot](slot.md) |
| `commerce:customer:timeline` | now | A card on One customer | [slot](slot.md) |
| `commerce:customer:side` | now | A card on One customer | [slot](slot.md) |
| `commerce:discount:actions` | now | A button at the top of One discount | [slot](slot.md) |
| `commerce:discount:side` | now | A card on One discount | [slot](slot.md) |
| `commerce:provider:side` | now | A card on One provider | [slot](slot.md) |
| `commerce:tax:buyers` | now | A section of Tax | [slot](slot.md) |
| `commerce:emails:campaigns` | now | A section of Emails | [slot](slot.md) |
| `commerce:settings:sections` | now | A section of Settings | [slot](slot.md) |
| `commerce:stores:columns` | not yet | A column on Stores | [slot](slot.md) |
| `commerce:store:cards` | not yet | A card on One store | [slot](slot.md) |
| `commerce:extend:cards` | now | A card on Extend | [slot](slot.md) |
| `commerce:module:side` | now | A card on One plugin | [slot](slot.md) |
| `commerce:developers:tools` | now | A section of Developers | [slot](slot.md) |
| `commerce:mobile:tabs` | not yet | A tab on Overview | [slot](slot.md) |
| `commerce:mobile:return` | not yet | A card on One return | [slot](slot.md) |
| `commerce:mobile:cart` | not yet | A card on One cart | [slot](slot.md) |
| `commerce:mobile:product` | now | A card on Product | [slot](slot.md) |
| `commerce:mobile:customer` | not yet | A card on One customer | [slot](slot.md) |
| `commerce:mobile:discount` | not yet | A card on One discount | [slot](slot.md) |
| `commerce:mobile:couriers` | not yet | A section of Shipping | [slot](slot.md) |
| `commerce:mobile:providers` | not yet | A section of Payments | [slot](slot.md) |
| `commerce:mobile:plugin` | not yet | A card on One plugin | [slot](slot.md) |
