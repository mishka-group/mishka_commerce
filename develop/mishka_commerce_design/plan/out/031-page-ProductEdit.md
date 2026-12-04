Page: Product editor: make or change a product, its variants and its texts
---
Part of #5, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner and the shop manager make a new product or change one: its texts in each language of the store, photos, options that build the variants, prices and costs, a set made of other products, where it shows, what is shown with it, what happens when it is sold out, its search listing, kind and tax. Everything is a draft on the page until Save. It replaces the product form of the shop platforms people know, with the variant matrix, the bundle and the pre-order in the same place.

## Where it sits
- Menu: none of its own; it lights "Products" (#29).
- Route: `/admin/dashboard/commerce/products/:id/edit`; a new product uses `new` as the id.
- Breadcrumb: "Commerce" (opens #23), "Products" (opens #29), then the product name or "New product". Title: "Edit <name>" or "New product".
- Opens it: "New product" of #29, "Edit product", "Change the parts", "Change" and "Translate" of #30, "Add a product" in the needs of #23, the missing texts of #39, "Open the editor" of #56, the product form slots of #58 and #59, the phone page #66, a toast link after Publish is refused.
- Opens from it: "Open the product" opens #30; after a create the toast opens the new #30; "Back to products" opens #29; "Languages of the store" opens #39; "Change the fields" opens #56; "Change stock on the Stock page" opens #34.
- Permission: `admin:dashboard:commerce:catalogue`.

## What it holds
Head: the status pill and "Not saved yet" when something changed. Action bar: Discard changes (when changed), Open the product (existing) or Back to products (new), Ask Automation (#3), Save ("Create product" when new, "Saving…" while it runs).

1. Error box after a first Save that failed: "N things need a look" and up to 8 lines (see Rules).
2. Plan banner when the plan of a store on Cloud is full (new product only): "The <plan> plan of <store> holds M products and all of them are used. You can fill this in, but it cannot be created before a place is free." Button "See the plans".
3. Main column, top to bottom: Name and text, Photos, Options and variants, A set of other products, the plugin point `commerce:product_edit:sections` (for example "Gift options" of the plugin Gift notes: a switch "Can be sent as a gift"), Custom fields (when the store has product fields), Delete this product (existing only).
4. Side column: Status (and Store), Where it shows, Shown with this product, Stock rules, Search listing, Kind, shipping and tax.
5. A sticky bar while something changed: "You have changes that are not saved", "Changed: texts, variants, stock rules.", Discard, Save.

## Tabs and filters
Language buttons in "Name and text": one per language of the store, the main one first; a dot gives the state of the other languages (green live, amber draft, grey not translated) and "N missing" counts empty name and description. No list filters: the part and product pickers search by name, option or SKU and show 3 hits.

## Forms
One form for the whole page. The gervaz mode is set in How to build it.

**Name and text** (one set a language; sub "One text for each language of <store>. Buyers see the one of their language.")

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Name in <language> | text | main language only | 120 at most in every language. Other languages: "Empty uses the name in <main>". |
| Tagline, one line under the name | text | no | "What makes it this one". |
| Description | text area | no | Shows "N characters". |

Under them: the state of the language and what buyers read; for the second language "Fill empty fields from <main>" and "Publish in <language>" or "Set as draft" (publish needs a name in that language; it takes effect on Save).

**Photos**: "Add a photo" or "Drop or pick", 8 at most ("A product holds 8 photos at most."), remove each; the first is the main photo for lists, cart and search.

**Options and variants**

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Option | text | yes | 3 options at most; no two with the same name (case ignored). "Size, colour…" |
| Values | chips plus "New value" and Add | one at least | No slash, no repeat in the option. Every combination is one variant, 24 at most. |
| Set for every variant | Price, Cost, Weight g, Apply | no | Price above 0, cost and weight 0 or more; empty means unchanged. |

The variant table, one row a combination (or "One size"): Variant (with "new"), SKU, Price, Before, Cost, Stock, Grams.

| Cell | Kind | Required | Rule or help |
|---|---|---|---|
| SKU | text | yes | Made as `<store prefix>-<3 letters of the name>-<3 letters of each value>`, "NEW" when the name has no Latin letter, a number added until free. Unique in the product and the store, case ignored. |
| Price | decimal | yes | Above 0; a whole number when the currency has no decimals. A set priced by its parts fills it. |
| Before | decimal | no | Empty, or higher than the price. |
| Cost | decimal | no | Buyers never see it. |
| Stock | whole number | new variants | 0 to 99,999. A saved variant shows its "to sell" and is changed on #34. |
| Grams | whole number | no | |

Footer: "N variants. Prices are in <currency> and hold R% tax." or "tax is added at checkout".

**A set of other products** (switch). Only one variant; it cannot be switched on while the product has units of its own on the shelf, nor while a batch on its way holds it: "Receive or remove its batch first: <batch name>." (the switch refuses, and so does Save). The phone cannot make a set.

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Parts | rows: units, part, in one set, to sell | one at least | 12 parts at most; units a whole number 1 to 99. Picker "Part of a name, an option or a SKU": variants of the store that count stock, are not a set, not archived and not in the set yet. |
| Price of the set | choice cards | yes | Its own price (typed in the variant row) or The sum of its parts, minus a percent. |
| Percent off | whole number | with the sum | 0 to 90, default 10. |

Below: what the set costs against its parts, and "It can sell N now: what its parts allow, and <part> holds it back." Then the plugin point `commerce:product_edit:set` ("another kind of set, such as one the buyer builds from a list of choices").

**Custom fields**: one field a product field of the store (#56), "*" when required (the screen reader hears only the name, with "required"), with the key. Each kind is drawn as what it is: Text (up to 120 characters), Number (0 to 9,999,999, two decimals at most), Date (year-month-day, the same day check as the discount dates), Link (a web address that starts with https://, up to 200), Choice (a select of its choices), Yes or no (a switch), File (a picker of the media files of the CMS), Record (a select with "None" and the records of that type, starting on the record the product picks). A value that breaks its rule gets a plain error under the field, such as "Care note has 140 characters. 120 at most."; nothing is cut. A required field left empty stops the save: "<name> is needed: give it a value." The values and the picks are part of the draft and are saved with the product.

**Status**: Live ("On the site. Buyers can find it and buy it."), Draft ("Only in the admin."), Archived ("Off the site and out of the lists, kept for the orders."). Store: a master making a new product picks it ("A product belongs to one store. A master picks it once; it cannot move later."); a change keeps the texts and resets the rest to that store. Otherwise the store and its currency show as text.

**Where it shows**: Type (select, "No type" or a type of the store); Collections kept by hand (chips to tick); Automatic collections, as it is now: each rule with "It is in", "Once it is live" or "Does not fit", computed before Save.

**Shown with this product**: Chosen by the shop ("Bought together, then the same collection.") or Picked by hand (search up to 40 characters, 8 at most, in the order added, remove each), then the plugin point `commerce:product_edit:related` ("such as a recommendation service").

**Stock rules**

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Count the stock | switch | | On. "Off for things that never run out, such as a made-to-order piece." |
| When a variant is sold out | choice cards | yes | Stop selling (default, "Buyers see "Sold out"."), Keep selling as a pre-order, Let buyers leave their email ("Tell me when it is back"). |
| Ships by | date | with pre-order | Today or later. Default 14 days ahead. |
| Pre-orders at most | whole number | no | 1 to 99,999, empty for no limit. |

Then the plugin point `commerce:product_edit:sold_out` ("such as a waiting list with a deposit").

**Search listing**: a preview (address, title, description); Page title (counter "N of 60", red past 60, empty uses "<name> · <store>"); Address `/products/<slug>` (follows the main language name in its own script, unique in the store, "Follow the name again" when edited; "The old address will redirect to the new one."); Short description (160 at most, empty uses the start of the description).

**Kind, shipping and tax**: Kind (Physical built in; Digital file needs the module that links Commerce to File seller; Subscription comes later), inside the plugin point `commerce:product_edit:kinds`; "Charge tax on this product" switch; Customs code ("such as 6912.00").

Save checks everything, writes the product, its variants, texts, photos, set, custom fields and record picks, hand collections and redirect at once, adds a log line ("Product created" or "Edited"), and moves every set priced by its parts. Toast: "<name> is created as a draft." or "... and live on <host>." or "<name> is saved. The site shows the new version." with "Open the product" and Undo, which takes back this save only. Nothing changed: "Nothing changed, so there is nothing to save."

## Actions
- Save: see Forms. With errors: "N things need a look before this can be saved." and the error box. With the plan full: the plan explanation.
- Discard: confirm "Discard your changes?" "The editor goes back to the saved product." ("an empty product." when new).
- Delete product (existing): refused while open orders hold units ("Ship them first, or set the status to Archived."); otherwise confirm by typing the name, "Delete for good". "Orders that were placed keep its name and price. This cannot be undone." Permission `admin:dashboard:commerce:catalogue`.
- Removing a value or an option that would drop a variant held by an open order is refused: "<variant> is in an open order. Ship or cancel that order first, then remove the variant." Ask Automation: the four product tasks of #30; the result lands as a draft in the fields, marked "not checked" for translations.

## States
- Gone and Another store: as on #30, with "it cannot be edited here". Not saved yet: the pill, the sticky bar and the leave question of #3.
- Errors: red fields and the box, shown only after the first Save.
- Store admin: the store is fixed. All stores: a master picks the store of a new product.

## Live
- `commerce:<store>:stock`: the "to sell" of saved variants and of set parts. The draft on the page is never replaced by a live change.
- `commerce:<store>:plugins`: a section, a kind, a set kind, a sold-out answer or a related source appears or leaves.

## Rules
1. A name in the main language is needed; every name is 120 characters at most.
2. A product has 3 options and 24 variants at most; each option has a name, no twin name and one value at least.
3. Every variant has a SKU unique in the store, a price above 0 in the currency's decimals, and a price before that is empty or higher.
4. A live product needs one photo; a product holds 8 photos at most.
5. The stock of a new variant is typed once (0 to 99,999); a saved variant's stock changes only through stock moves.
6. A set is one variant, 1 to 12 parts of 1 to 99 units, 0 to 90 percent off; it has no stock of its own.
7. Pre-order needs a ship-by day not in the past; the cap is 1 to 99,999 or none.
8. The address is not empty and unique in the store; a changed address redirects the old one.
9. The short description for search is 160 characters at most.
10. A product's store is chosen once and never changes.
11. A product held by an open order is not deleted and does not lose that variant.

## Data
- Reads: `Product`, `ProductText`, `Variant`, `OptionType`, `Photo`, `Bundle`, `Collection` and `CollectionRule`, `StockLevel`, `CustomField`, `OrderLine` (bought together), `StoreProfile` (prefix, languages, currency, tax); the plan cap from #63.
- Writes: `Product`, `ProductText`, `Variant`, `OptionType`, `Photo`, `Bundle`, the hand list of `Collection`, a starting `StockMove` for new variants, the redirect of the CMS.
- Aggregates: held units by variant (delete and remove checks), stock of the parts.

## How to build it
- gervaz form (#3): `:tabs` for an existing product and `:wizard` for a new one where each step saves a draft; the sections above become the tabs and steps (Text, Photos, Variants, Set, Where it shows, Stock rules, Search, Kind and tax). Uploads, relation pickers (collections, parts, shown with) and a key list; the variant matrix is a custom field type.
- One read loads the product with variants, texts, photos, set and collections; one `:save` action writes them in one transaction.
- Installer events: `commerce:product_edit:sections` (returns a section with its fields), `commerce:product_edit:kinds` (returns a kind), `commerce:product_edit:set`, `commerce:product_edit:sold_out`, `commerce:product_edit:related` (each returns a choice and its settings). Save fires `commerce:product:before_publish` when it goes live, `commerce:product:created` or `commerce:product:updated`, and `commerce:product:published`; Delete fires `commerce:product:before_delete` and `commerce:product:deleted`.
- Ask Automation as on #30 (#22).
- Tests: each check of Rules; SKU generation and collisions; 24 variant cap; set limits, sum price and the set following a part's new price; pre-order day; address uniqueness and redirect; store chosen once; delete refused with held units; discard; custom required fields; tenant isolation.

## Depends on
- #5; #16 for the plan cap; #14 for custom fields; #7 for languages and redirects. Pages: #29, #30, #34, #39, #56, #58, #66.
- #19 (variant matrix field type, wizard that saves each step), #22 for Ask Automation.

## Decisions taken in the design
- One page edits every part of a product; Save writes everything at once.
- Stock of a saved variant is not typed here.
- Options make every combination; no variant is removed by hand.
- A set is a product of one variant whose stock is its parts.
- Each language has its own state; the main language follows the product status.
- Kinds other than Physical come from modules.
- Form mode: an existing product is a gervaz `:tabs` form whose tabs are the sections of the page, drawn one under another on a wide screen, with one Save. A new product uses the same sections as a `:wizard` that saves a draft at each step, as the phone page #66 draws it.

## Done when
- [ ] A new product with three options gets its variants and SKUs and is created as a draft.
- [ ] Every rule above refuses Save with its line in the error box.
- [ ] A set shows what its parts allow and follows the prices of its parts.
- [ ] Pre-order and "tell me when it is back" save and show on #30.
- [ ] A changed address redirects the old one.
- [ ] Delete is refused while an open order holds the product.
- [ ] A plugin adds a section, a kind, a set kind, a sold-out answer and a related source; switched off, none shows.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
