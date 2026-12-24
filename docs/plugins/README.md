# Write a plugin

A plugin is one or more modules in a package of yours. Each joins Commerce at one name, with a contract that checks it as it compiles. The store owner
turns it on and off on the page Extend, for each store. Commerce is not changed.

1. Pick what you add, below, and open its page.
2. Write the module. The pages of [usage-rules.md](../../usage-rules.md) have a whole one for each, which our own tests run.
3. Prove it with the test case its page names.
4. Let your application supervise the module, as every mishka_installer plugin. That is the whole registration, and it is on the page Extend from then on.

[events.md](events.md) is the table of every name.

## What you can add

| Page | What | Contract |
|---|---|---|
| [block.md](block.md) | A block for the pages of the shop | `MishkaCommerce.Plugin.Block` |
| [carrier.md](carrier.md) | A courier | `MishkaCommerce.Plugin.Carrier` |
| [collection_rule.md](collection_rule.md) | A rule for a collection | `MishkaCommerce.Plugin.CollectionRule` |
| [discount_kind.md](discount_kind.md) | A kind of discount | `MishkaCommerce.Plugin.DiscountKind` |
| [distance.md](distance.md) | A way to measure a distance | `MishkaCommerce.Plugin.Distance` |
| [email.md](email.md) | An email the store sends | `MishkaCommerce.Plugin.Email` |
| [email_channel.md](email_channel.md) | A way to write to a buyer | `MishkaCommerce.Plugin.EmailChannel` |
| [email_word.md](email_word.md) | A word in the text of an email | `MishkaCommerce.Plugin.EmailWord` |
| [feed.md](feed.md) | A product feed | `MishkaCommerce.Plugin.Feed` |
| [field_kind.md](field_kind.md) | A kind of custom field | `MishkaCommerce.Plugin.FieldKind` |
| [flow_step.md](flow_step.md) | A step of the order flow | `MishkaCommerce.Plugin.FlowStep` |
| [io_format.md](io_format.md) | A format of files | `MishkaCommerce.Plugin.IoFormat` |
| [io_source.md](io_source.md) | A source of rows | `MishkaCommerce.Plugin.IoSource` |
| [market.md](market.md) | A source of exchange rates | `MishkaCommerce.Plugin.Market` |
| [notice.md](notice.md) | A notice | `MishkaCommerce.Plugin.Notice` |
| [need.md](need.md) | Something that waits for a person | `MishkaCommerce.Plugin.Need` |
| [order_document.md](order_document.md) | A paper of an order | `MishkaCommerce.Plugin.OrderDocument` |
| [palette.md](palette.md) | Colours for a product without a photo | `MishkaCommerce.Plugin.Palette` |
| [pay_way.md](pay_way.md) | A way to pay | `MishkaCommerce.Plugin.PayWay` |
| [policy_page.md](policy_page.md) | A policy page of the shop | `MishkaCommerce.Plugin.PolicyPage` |
| [product_kind.md](product_kind.md) | A kind of product | `MishkaCommerce.Plugin.ProductKind` |
| [question.md](question.md) | A question | `MishkaCommerce.Plugin.Question` |
| [rate.md](rate.md) | A kind of delivery rate | `MishkaCommerce.Plugin.Rate` |
| [return_reason.md](return_reason.md) | A reason for a return | `MishkaCommerce.Plugin.ReturnReason` |
| [return_way.md](return_way.md) | A way something comes back | `MishkaCommerce.Plugin.ReturnWay` |
| [rule_part.md](rule_part.md) | A part of an automatic rule | `MishkaCommerce.Plugin.RulePart` |
| [search_source.md](search_source.md) | A search for the shop | `MishkaCommerce.Plugin.SearchSource` |
| [segment_field.md](segment_field.md) | A field for a segment of buyers | `MishkaCommerce.Plugin.SegmentField` |
| [tag.md](tag.md) | A script on the pages of the shop | `MishkaCommerce.Plugin.Tag` |
| [tax_service.md](tax_service.md) | A tax service | `MishkaCommerce.Plugin.TaxService` |
| [texts.md](texts.md) | Texts to translate | `MishkaCommerce.Plugin.Texts` |
| [slot.md](slot.md) | A part of a page | `MishkaCommerce.Slot` |

## What every plugin says

| Option | What it is |
|---|---|
| `key:` | Its own name: your package, a dot and a word (`my_shop.points`) |
| `label:` | The name a page shows |
| `summary:` | One sentence on what it does |
| `plugin:` | The key of the plugin it is a part of, when several modules have one switch |
| `on_by_default:` | Whether a store that never touched the switch has it on |
| `priority:` | Where it comes among the plugins of its name, low first |
| `settings:` | The guarded_struct a store fills in on your plugin's page |
| `always_on:` | No store may turn it off: another part of the shop stands on it |
| `maker:` | Who made it |
| `mark:` | What it is drawn with: `image`, a path the site serves, before `icon` with its `colour` and `ink` |

## Several modules, one plugin

Give one module the plugin's own `key`, and say its `label`, `mark`, `maker` and `settings` there. Every other module has a key of its own and names the
first with `plugin:`. They are one entry on Extend with one switch: off takes all of them away, in that store alone.

## What a plugin is held to

- One that raises or is slow never takes a page or an order down with it. It is left out, or refuses where it was asked first, and the page of the plugin
  counts it with the name of the error.
- A secret goes into `settings:`. It is sealed, and no page shows it again.
- Another store's data is never yours: read with `tenant: site_id`.
