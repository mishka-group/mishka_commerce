Page: On a phone: catalogue: one product, a new product from the camera, stock and counting
---
Part of #17, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner or a helper in the stock room, with the phone in one hand. They look at one product and change its price and stock, make a new product from the camera, see what runs low and what is on its way, count the shelf by scanning, and keep collections in order. It is the same admin as One product (#30), Product editor (#31), Stock (#34), Collections (#32) and One collection (#33) on a narrow screen, not another app. Rules and data of those pages hold here; this issue says only what the phone changes.

## Where it sits
- Menu: bottom bar tab "Products" (the phone frame of #64). Stock and Collections are chips under the Products tab; the chip of the screen in view is left out.
- Route: the same routes as the big pages (`/admin/dashboard/commerce/products/:id`, `.../products/:id/edit`, `.../stock`, `.../collections`, `.../collections/:id`) at a narrow width. The phone has no route of its own.
- Breadcrumb: none on a phone. The header shows a back button ("Back to the stock", "Back to the product", "Back to the collection", "Back to the collections") or the store tile, the title and the bell.
- Opens from: Products on the phone (#64) opens One product; Stock on the phone from On a phone: the day (#64). From here: the plan line opens Plan and usage on the phone (#69); "Open the editor" opens Product editor (#31); "More" opens the rest of the menu (#65, #67, #68, #69).
- Permission: `admin:dashboard:commerce:catalogue` for products and collections, `admin:dashboard:commerce:stock` for Stock, count and receive.

## What it holds
Screen by screen. Each screen has one wide action at the thumb with a short line under it.
1. **One product.** A tile in the colour of the first variant, the name, the name in the store's language when it has one, the tagline or "N variants" (and the store in All stores), the rating "N stars, N reviews" only when the plugin Product reviews is on. Price ("from" and "to" when variants differ, or "was" with the struck price). A state word (Live, Draft, Archived) and one switch for the site.
   - A banner, one of: Archived (kept for old orders); Draft (what it still needs: a photo or a price); "Off the site: sold out" (when the store setting takes sold out products off the site); sold out, with how many buyers wait and the batch that brings it back; runs low, with the units left and the low mark. A banner with a target opens it (the batch on Stock, or the price and stock sheet).
   - Three quick buttons: Photo, Share, Duplicate.
   - "Stock by variant": up to 6 variant tiles (label, units to sell, "Sold out" or "N buyers wait", "Low" or "In stock", "+N" coming). A tile opens the price and stock sheet on that variant.
   - Plugin point `commerce:mobile:product`: a card of a plugin under the stock (a supplier, a hint when to order again).
   - "Sold in 30 days": units and money, and a bar for each day; today is the dark bar. Tooltip: "N days ago: about N sold".
   - Action: "Change price and stock" (opens the sheet on the first sold out, else first low, else first variant).
2. **Price and stock sheet.** One variant at a time: chips when a product has 2 or 3 variants, a pager "N of M · N changed" when it has more. A dot on a chip marks an unsaved change. Price with minus and plus, "struck through" switch when the price goes down, "To sell" with minus and plus and its note (on the shelf, held by orders, or the change "+N, was N"), the reason (Counted, Received, Damaged, Correction), the barcode of the variant and Scan. A foot line: buyers who wait, or the batch that brings more, or the low mark.
3. **New product**, a wizard of five steps: Photo, Name, Options, Stock, Review. Step dots on top (a later step opens only once reached) and a line "Saved as a draft in <store>" or "Not saved yet. The first Next makes it a draft."
4. **Stock.** Chips "Low N", "Sold out N", "All N", "On its way N". Up to 5 variant cards: tile, product name, variant label, SKU (and store), units to sell, state pill (", draft" added when the product is not live), on the shelf and held, buyers who wait, "+N on <day>", the shelf place when the plugin Warehouse is on. A card opens the price and stock sheet. On its way: up to 3 batch cards (name, day, "due today" or "in N days", "+units", up to 3 lines, and "Brings back N sold out variants, N buyers wait" or the supplier).
5. **Count the shelf.** "N of M counted", a progress bar, "Last: <variant>" and "Start over". Six rows around the next one to count: a tick, name, variant or SKU, "books: N" when the count differs, the shelf place (Warehouse plugin) and minus, number, plus. Two buttons at the thumb: Scan and "Save the count".
6. **Collections.** Chips "All N", "By hand N", "By rule N". Up to 5 cards: product tiles, name, local name, line, product count, kind pill, place chip (Hidden, In the menu, On the home page, By its address), a "Product reviews" chip or "Its plugin is off" when a rule needs that plugin, store in All stores.
7. **New collection**, two parts: name and kind, then the rule.
8. **One collection.** Tiles, name, local name, note and store, kind pill, place pill (Hidden, On the home page, On the site), a menu switch "In the menu of <host>". For a rule collection: the first 2 rules with "N fit" each and "one has to fit" or "all have to fit". For one by hand that is sorted otherwise: "Sorted: <order>." and "Order by hand". Products: first 5 with their place, sub line and up and down arrows when ordered by hand.
9. **Add products / Add a rule** to a collection.
10. **More**: the shared sheet of #64.

## Tabs and filters
- Stock chips: Low, Sold out, All, On its way, each with its count. Low and Sold out count variants of live products only, by the same rule as Stock (#34). The first chip with rows is the default (Low, else Sold out, else All). Sort: sold out, then low, then in stock; fewer units first.
- Collections chips: All, By hand, By rule.
- Add products: search over name, local name and tagline; 5 a page; "Show the next" and "Back to the first"; "1 to 5 of N · N ticked".
- No saved views on the phone; the big pages keep them.

## Forms
Every form is a full sheet inside the phone with Save at the thumb; the gervaz form in a sheet.

**New product** (wizard; each Next saves the draft).
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Store | choice cards | in All stores | "Which store sells it?" Hidden once the draft exists. |
| Photos | camera or gallery | no | Up to 8. The first is "Main". A press on a photo removes it. |
| Name, in <first language of the store> | text | yes | 1 to 80 letters. |
| Price in <currency> | number | yes | Above 0, at most 9,999,999; whole number when the currency has no decimals. Note: tax included or added at checkout, per the store. |
| What buyers read | area | no | Up to 1,200 letters; counter "N of 1,200" or "can wait". |
| Kinds | choice cards | yes | One kind (one price, one stock) or Several kinds. |
| What differs? | chips | when several | The options the store uses already (up to 3 shown), else Size and Colour. |
| The kinds of <option> | key list | when several | 2 to 5 values, 20 letters each, no repeat (any case); suggestions from the store. |
| On the shelf, per kind | number | yes | Whole, 0 to 99,999. |
| Keep selling when it is sold out | toggle | no | Off. "Orders come in, you ship when it is back." |
| Put it in a collection | chips | no | The store's collections kept by hand, first 5. |
Save: the first Next makes a draft (product log line "Draft created", "On a phone, from the camera"); toast "Saved as a draft: <name>. Each Next saves it again." Later steps save only a change: "The draft is saved: <name>." Publish (on Review, only with a photo, a name and a price) sets it live, adds it to the ticked collections, logs "Published" and opens the product: "<name> is live on <host>. It is in N collections." Without what it needs, the button reads "Add a photo to publish" or "Finish name and price" and goes back to that step.
SKU: the store's prefix, the first 3 letters of the name, and the first 3 of the kind ("<prefix>-MUG-LAR"); a number is added until it is free in the store. A barcode is made with it. Two options at once or a price for each kind are made in #31 ("Open the editor").

**Price and stock** (one sheet, every variant saved once).
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Price in <currency> | number with minus and plus | yes | 0 to 9,999,999; step 1, or 100 when the currency has no decimals. |
| Struck through | toggle | no | Only when the price goes down; keeps the old price as the compare price. |
| To sell | number with minus and plus | yes | Whole, 0 to 99,999. Minus at 0 says "It cannot go under 0." |
| Reason | chips | yes | Counted (default), Received, Damaged, Correction. |
Save: a price change writes the variant and a product log line "Price changed"; a stock change writes one `StockMove` per variant with the reason and the note "Changed on a phone". Toast: "<name>, <variant>: the price is <money>, N to sell." plus "The CMS mailer tells the N buyers who waited." when a sold out variant comes back. Undo puts the price back and writes a "Correction" move. Back with a change asks "Leave without saving?".

**New collection**
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Store | choice cards | in All stores | "Which store shows it?" |
| Name | text | yes | Up to 40 letters, not the name of another collection of the store (any case). |
| How is it filled? | choice cards | yes | By hand (you pick the products) or By a rule (it fills itself). |
| Show in the menu of the shop | toggle | no | On. Off keeps it reachable by its address. |
| Rule (when by a rule) | chips and a value | yes | Price under, Price over, Has the option, Name contains, Type is, Not sold out, Rating from (only with Product reviews). No value for "Not sold out". The count of live products that fit shows at once. |
Save: "<name> is made and is in the menu of <host>." By hand goes on to Add products; by a rule opens the collection. Undo removes it.

## Actions
- Site switch on One product: live to draft ("<name> is a draft now. Buyers no longer find it."), draft to live only with a photo and a price above 0, archived to draft. Undo for each.
- Photo: adds a photo from the camera, at most 8. Share: the phone's share sheet with the product address, only when live. Duplicate: confirm "Duplicate <name>?"; a draft copy "(copy)" with stock 0 and every SKU ending in "-COPY"; the phone shows the copy; Undo.
- Receive <batch> (On its way): confirm with every line; puts the units on the shelf with a "Received" move; tells waiting buyers; Undo writes a "Correction".
- Count the shelf: Scan ticks the next variant with the number of the books; a tick does the same or clears it; Save writes a "Counted" move for each variant that differs ("Shelf count of <day>, on a phone"). When nothing differs: "The count matches the books". Undo writes "Correction" moves.
- Collection: menu switch (Undo), "Order by hand" (Undo), up and down arrows (first and last say why they do nothing), Add products (to the end of the list), Add a rule ("The collection has this rule already." for a twin).
- Export in the action bar (columns Kind, Name, Variant, SKU, Price, To sell, State). "Start again" resets the four phones.
- Ask Mishka Automation: on the Photo step and on Name, only when the plugin is on and a photo exists.

## States
- Loading: card skeletons in the phone. A list shows its first cards and fades at the foot.
- Empty: "Nothing runs low", "Nothing is sold out", "Nothing is on its way" (a batch is noted on Stock on the big screen), "No collection here yet", "No product in it yet", "No product fits now", "Every product is in it already".
- Nothing found: "No product fits "<text>". Try a shorter word."
- Pills: product Live, Draft, Archived; stock In stock, Low, Sold out; collection By hand, By rule.
- Plan full (Mishka Cloud): "N of M products of the <plan> plan are used, so a new one does not fit." A store admin sees it locked: "Only the owner of this install, a master user of the CMS, changes the plan."
- All stores: every card names its store; a new product, a new collection and a count start with the store.
- Errors are the field lines above, and the action reads what is wrong ("A number is not right yet.", "Nothing is changed yet.").

## Live
- `commerce:<store>:stock`: units, pills, the Low and Sold out counts, the banner and the count's "books" numbers move.
- `commerce:<store>:orders`: "held by orders" and "Sold in 30 days".
- `commerce:<store>:plugins`: the rating, the shelf place, the Automation button and the slot appear or leave.

## Rules
Rules of #30, #31, #32, #33 and #34 hold. The phone adds:
1. A product goes live only with at least one photo and a price above 0.
2. A product holds at most 8 photos.
3. Every stock change is a `StockMove` with a reason; no number is edited in place.
4. A copy starts at stock 0 and its SKUs end in "-COPY"; it counts toward the plan cap.
5. The new product wizard holds at most one option with 2 to 5 values; more is the editor's.
6. A count saves only the variants that differ from the books.
7. A sold out variant that gets stock makes the CMS mailer write to the buyers who wait.
8. A rating rule exists only while Product reviews is on; with the plugin off the rule says "its plugin is off".

## Data
Reads: `Product`, `Variant`, `StockLevel`, `StockMove`, `Collection`, `CollectionRule`, `StoreProfile` (prefix, currency, languages, tax included), batches on their way (#34), `CustomField` where a plugin adds one.
Writes: `Product` (status, photos, new draft), `Variant` (price, compare price), `StockMove`, `Collection` (items, order, menu, rules).
Aggregates: low and sold out counts, units sold in 30 days, products of a collection, products that fit a rule, buyers waiting on a variant. Each is the same aggregate as the big page.

## How to build it
- No phone LiveViews. Each big page renders its narrow shape: the gervaz table as cards, chips for tabs, the form as a sheet, a bottom action bar. The phone frame and bottom bar come from #64.
- One product, the sheet, Count the shelf and the camera field are custom templates of Commerce made of gervaz parts; the new product is the gervaz `:wizard` form of #31 in a sheet, each step saving the draft.
- Lists by streams, reads async, 5 cards a load; one read for a screen, the counts in one grouped aggregate.
- Camera and scan use the browser's file input with `capture` and a barcode read; no native code.
- Events: `commerce:mobile:product` (gets the product, returns cards), `commerce:product:before_publish`, `commerce:product:published`, `commerce:stock:before_move`, `commerce:stock:came_back`.
- Automation: the job "Name and text from a photo" (#22); its draft is shown and used only on "Use this draft".
- Tests: 390 px wide, no sideways scroll, 44 px targets; publish refused without a photo or price; wizard save on each Next; SKU uniqueness; count with and without differences; receive and Undo; collection order arrows; All stores and store admin.

## Depends on
- #17; pages #30, #31, #32, #33, #34, #64; #63 for the plan cap.
- #19 (gervaz cards and sheets), #22 (Automation draft).

## Decisions taken in the design
- One product shows one switch for the site and one main action: "Change price and stock".
- Price and stock of every variant save in one press, with a reason for the stock.
- A new product is five short steps and a draft from the first Next.
- The phone wizard stops at one option with five values; the variant grid stays in #31.
- Counting is ticks plus a scan, saved once; with Warehouse on, rows follow the shelf order.
- Open: "tell me when it is back" requests have no resource in the names list; #34 should name one.
- Open: the name of a store whose first language is not English is kept as its local name; where the English name comes from without Automation is not decided.

## Done when
- [ ] Every screen above is reached and used at 390 px wide, and nothing scrolls sideways.
- [ ] Price and stock change on the phone show at once on #30 and #34, with the stock log line.
- [ ] A new product made from the camera is a draft after the first Next and goes live from Review.
- [ ] A count saves only differences, and Undo takes them back.
- [ ] Receiving a batch tells the waiting buyers.
- [ ] Without Automation, Warehouse or Product reviews, nothing of them shows.
- [ ] All stores asks for the store; a store admin sees the plan locked.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
