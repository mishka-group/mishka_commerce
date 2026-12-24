# The storefront: a guide of the area

Read this before you change `lib/mishka_commerce/storefront/`, the blocks in `priv/kit_src/`, the page Storefront, or build on them (the
cart, the account of a buyer). Why it is so is in ADR 0039 to 0045, 0048, 0060 and 0066.

## Where things are

| What | Where |
|---|---|
| what a block asks | `storefront.ex`: `listing/3`, `few/4`, `product/3`, `related/4`, `collection/3`, `collections/4`, `filters/2`, `currencies/2`, `policies/3`, `open?/1` |
| who looks: language, currency, person | `storefront/visitor.ex` |
| what a page read once, for its head, frame and blocks | `storefront/source.ex` |
| a product as it is shown, everything said | `storefront/item.ex`, made by `items.ex` |
| the price, its tax words, the sale, "from" | `storefront/price.ex` and `words.ex`: the one place |
| a collection as it is shown, the bar's and a block's collections | `storefront/groups.ex` |
| what an address may ask, and its answer | `storefront/listing.ex`, `filters.ex`, `terms.ex`, `__preparations/asked.ex` |
| where a page of the shop is | `storefront/address.ex`: by the `record` in the page's `extra` |
| the pages behind the links of an email | `mail/link_pages.ex`; read the guide of the emails |
| the pages, the blocks and the words of a fresh store | `storefront/pages.ex`, `kit.ex`, `words.ex`, written by `provision.ex` |
| the pages of rules | `storefront/policies.ex`, their first texts in `storefront/policy_texts.ex` |
| head, frame, sitemap, a moved page | `storefront/hooks/`, `rich_data.ex`, `editions.ex` |
| feeds | `storefront/feeds.ex`, `product_feed.ex`, `feed_part.ex`, `__changes/build_feed.ex`, `feed_controller.ex` |
| what is counted | `storefront/tally.ex`, `search_term.ex`, `visit_day.ex` |
| the admin page | `live/admin/dashboard/storefront/`; its rows are resources with no table: `shop_page.ex`, `policy_row.ex`, `block_row.ex`, `search_rules.ex` |
| who may show and publish a page | `storefront/keeper.ex` |
| test verbs | `MishkaCommerce.Test.Storefront`: `shop_pages`, `visitor`, `listing`, `sees`, `translated` |

## Change a block

1. Edit `priv/kit_src/commerce-<name>/template.heex` or its `component.json` (what a seller may set, in `attrs`).
2. `mix mishka_commerce.kit.build --yes` writes `priv/cms_ui_kits/mishka_commerce.json`. Never edit that file.
3. A new sentence is `t("...")` in English, and nothing more: `Kit.keys/0` reads it off the bundle, and a site gets a row for it in each
   of its languages, to translate on the CMS page Translations. One that counts gets its one and its many in `@counted` of `words.ex`.
   The page Languages and currencies tells a seller how many words are still in English and leads there.
4. A site that is there keeps its own block until its seller takes the new one: the page Storefront offers it, in the CMS's own window
   "check and repair". A block somebody edited is changed only when they tick it.

A block has no comparison of money, no rule and no query. When one needs a new fact, `Item` gets it.

## In which language

- A visitor reads `visitor.reads`, in that order: their language, those it falls back to, the main one, the others. A product is
  told in the first live words of it, in a list, a search, a set, a feed and on its page, and is never left out for want of a
  translation. A read loads them with `FirstText.nearest_first/2`, so the first text is the one.
- Its page in a language with no words of its own answers at the slug of the words it shows. The `canonical` of the head is the address
  of the language those words are in, and `hreflang` names only languages there are words in (`Editions`).
- A language falls back as the CMS says (`TranslationsState.chain/2`), never by cutting a code at its dash: `zh-Hant` is not `zh`.
- A picture in a block is `Picture.picture/1` with a true `sizes`, or `Components.at/2` where only an address is at hand.

## What must stay true

1. Every read of a visitor goes through `public_*` actions with the visitor as `actor`. `authorize?: false` is only for counts of
   things that are no secret, and for the ids of a search source, which are read again.
2. A public field a guest may not read is closed with `field_policies` and cannot be filtered or sorted by.
   `test/mishka_commerce/visitor_leaks_test.exs` finds one that is not.
3. An address never fails and never tells: an unknown parameter is not read.
4. What `commerce:product:before_show` refuses is nowhere: page, list, search, feed, sitemap, rich data. `Shown` is asked by all.
5. A page of the shop works with no JavaScript as far as looking goes, right to left, dark, at 360 px, and by the keyboard.

## What a page reads

A page is read twice for each visit, for its HTML and for its socket, so a query here counts double.

- **What two of them need is in `Source`, read once**: the visitor (with `open?`, whether the store sells), the menu, the product or the
  collection, and the languages it is in. The frame, the head and the blocks take it from there. It lives as long as the page is looked at
  and no longer, so no price and no stock is ever older than the page.
- **A list costs the same for one product and for a hundred.** A new fact of a card is loaded for all of them in `Items.loads/1`, a new
  column in `Items.selects/0`. A list counts what there is only when its first page is full.
- **The pictures of collections** come together, for any number of them (`Groups.pictured/2`).
- `test/mishka_commerce/storefront/page_reads_test.exs` holds the number of queries of each page with 1, 8 and 100 products. When a new
  block has to read, raise its bound on purpose.

## What the cart gets (lane 5.1)

- The slot `buy` of `commerce-product` and of `commerce-product-card` is given the `Item`. `item.buy.variant_id` is the variant it would put
  in, nil while the visitor must choose on the product's page. `item.buy.way` is `:add`, `:pre_order`, `:tell_me` or `:none`.
  It holds no price and no units: the cart asks both again.
- `Storefront.open?/1` is false for a store that is paused or closed: then `way` is `:none` everywhere.
- Input of a visitor is drawn by `commerce-field`, the one block with an `<input>` (ADR 0018).
- `Policies.links(visitor, "checkout")` answers the live pages of rules a checkout must link. `Policies.still_needed/1` says which an open
  shop has not published.
- The legal name, the address and the phone are hidden fields of `StoreProfile`: read them as the actor who asks, never as the system,
  for anything a person reads or publishes (`Policies.text/4`).
- A line of an order takes the words of its options with `options_label(language: …)`, in the language its name is taken in (ADR 0049).
- `MishkaCommerce.Settings.get/2` of `commerce.checkout.guest`, `.phone`, `.note`, `.terms` and `.newsletter`: the seller sets them on the page
  Storefront, and nothing obeys them until the checkout does.
- The pages `commerce:cart` and `commerce:checkout` go into `Pages.kinds/0`. The admin page already asks before it stops one of them.
- `Address.page(visitor, "commerce:cart")` is the address of each, wherever the seller moved it.

## The products of a collection

A list is the one read `Product :public_shelf`, and `Listing.read(visitor, params, collection: slug)` keeps it to a collection with
the preparation of `:public_in_collection` (`Catalogue.Preparations.InCollection`): the same rule, so a search, a price or an option
narrows a collection as it does the shop. Its own order is `:featured`. `MishkaCommerce.public_products_in_collection/3` is for who needs the
products and no filters. The block `commerce-product-list` takes the collection of the page, or the one a seller names.

## The picture of a product and the choice of an option

Both are the shared look of Commerce (ADR 0046) through `Storefront.Look`: a photo first, else the colour and the icon the seller gave. The
blocks `commerce-picture` and `commerce-product-options` draw them. A photo of one variant is never shown for another.

## Traps

- An order that adds up something for each product reads a large store row by row. `Product.sold_lately` adds up once for the store.
- The words of a search are written and asked by `SearchFunctions` (ADR 0048). Ask `mishka_commerce_words(language, name, tagline,
  description)` letter for letter as the index has it, else every product is read. A changed function is a new version of the
  extension and a new index.

- A page and a component are compiled into modules of the node: a test that draws one is `async: false`.
- A field with `filterable? false` cannot stand in the `where` of a trigger or in a plugin's filter, not even without a policy: the job then
  fails and says so only in the log. A field only a job reads is `public? false`.
- A count of a list stops at a thousand (`at_least?`), and still counts what a plugin keeps back.
- `Kept` holds the options of a store in memory, and is dropped by a notice of `products`: a test that writes around the actions
  sees the old ones.
