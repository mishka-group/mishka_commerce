# Catalogue data (lane 2.1)

A store has products with options, variants, words in each language, photos, sets and related products;
the rules around them; and the contract a package joins to sell something that is not a parcel. No pages.

## Done

- Seven resources in `lib/mishka_commerce/catalogue/`: `Product`, `ProductText`, `OptionType`, `Variant`,
  `Photo`, `Bundle`, `RelatedProduct`. Only a product's own save writes its parts (ADR 0019,
  `Catalogue.Content`).
- `Plugin.ProductKind` with its `Sold`, `Line`, `Buyer` and `Part`; `Catalogue.Kinds` asks a kind and
  turns one that fails into a refusal.
- In the test kit: `Test.Catalogue`, `Test.ProductKindCase`, `Test.Kinds.Voucher`, `Test.VisitorLeaks`.
- `Catalogue.Samples`: 10, 8 and 6 products of the design, made and set live by the real actions.
- **What a visitor could find out.** A filter or a sort on a hidden field told its value: through
  `Variant.public_product` and `RelatedProduct.public_related_product`, and in `StoreProfile`, where a
  `select` alone kept the goal and the legal name back. All are refused now, and
  `visitor_leaks_test.exs` walks every resource for the next one (AGENTS.md, rule 25).

## A world

A mug with two sizes, a plugin that wants a type before a product goes live, and a set of two mugs whose
price follows them (`MishkaCommerce.Test.World.story/1`):

```
kiln: owner publishes the mug -> refused: status Say what type it is.
kiln: owner gives it a type -> done
kiln: owner publishes the mug -> done
kiln: owner raises the mug's price -> done
kiln: owner deletes the mug -> refused: status is a part of a set: take it out of the set first
kiln: packer hides the mug -> refused: forbidden
```

## Checks

| Check | Result |
|---|---|
| `L/bin/ci`, every step | passed; 358 tests in about 37 seconds, 26 of them in sync tests (the catalogue's own are async) |
| The leak test with a planted resource, each closed relationship opened again, and the cost open to filters | red each time, by name |

## What the next lane must know

| Lane | Calls |
|---|---|
| 3.1 Products | `Catalogue.counts/1` for the tabs and tiles; `list_products` with `load: [:variant_count, :price_from, :price_to, :is_set, :language_states, main_photo: [:picture], name_in: %{language: ...}]`, the same number of queries for any page; the search is `Ash.Query.filter(found_by(text: ^text))`; `list_product_types`; `Catalogue.each_product/3` for the marked rows, `Catalogue.reprice/2` for prices typed in the list, each 100 at most, answering what was done and what was refused with its name |
| 3.2 One product, 3.3 the editor | `create_product` and `update_product` with `content:`; a list given is the whole list, and an error's path is `[:content, :variants, 2]`. `draft_step` for the wizard. `set_product_language`, `publish_product` and the rest move it. Give the form `on_error &Meanwhile.on_error/2`: `version` is there and a stale save is refused |
| 3.4 Stock | your count goes into `ToSell.of/3` as `counted`, and becomes its default; `Variant.low_from`; add a holder to `Catalogue.Holds` |
| 4.3 The shop | the `public_*` calls and the `public_*` relationships only. An address nobody has: `former_product_text/2` gives the text to send the visitor on to |
| 5.1 Cart | `public_variants/2` with all the ids at once, then `Kinds.can_sell/2`, `needs_delivery?/1`, `tracks_stock?/1` with a `Sold.of/3` |
| 5.2 Orders | keep the line's facts as they were sold (`ProductKind.Line`); add a holder for open orders; an archived product keeps its rows |
| 8.3 Product kinds | build the `Line` when the order is paid and call `fulfil/2`, `revoke/3`, `restore/2` from a job; what is true of every kind is in `ProductKindCase` |
| Who counts what is bought together | `RelatedProduct` `:system_bought_together`, an upsert of a pair with its place |

- **Limits**: 3 options, 24 variants, 8 photos, 12 parts of up to 99 units, 8 related products, 100 rows at
  once. More is refused with a sentence, never cut off.
- **Closed to filters**: cost, low mark, tags, a kind's data, the draft's step. Ash closes them for an
  admin's filter as well. A page that filters on one adds a private calculation with an argument, like
  `found_by`. The admin's relationships (`variants`, `product`, ...) are private: load them, no JSON:API
  includes them.
- A set whose price follows its parts changes with them, in the same transaction, and each is told.

## Against the plan

- The address is on `ProductText`, one a language, not on `Product`.
- There is no `language_group_id` and no stored `not_translated`: a language with no row is that.
- `can_sell?/2` is `can_sell/2`, since a refusal has a sentence for the buyer; `revoke` and `restore` take
  how many units, since a refund may be of some.
- `optimistic_lock` is a change of our own: AshEvents refuses the atomic one.

## Unfinished

In `TODO.md`, under Catalogue: options and photo texts in one language, swapping two SKUs in one save, the
plan's cap without a number, the stock filters, and `Holds` with no holder yet.

## Questions

None. What was decided without asking is in ADR 0019 and `FRICTION.md`.
