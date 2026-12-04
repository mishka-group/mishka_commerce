Page: One product: one product with its variants, stock and sales
---
Part of #5, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner and the shop manager open one product to see how it stands: each variant with its price, stock, what open orders hold and what is on its way, how it sold in 30 days, the latest orders that took it, where it shows on the site, which languages are live, what one unit leaves for the store, and what happened to it. From here they publish it, take it off the site, duplicate it, change the stock of a variant and open the editor.

## Where it sits
- Menu: none of its own; it lights "Products" (#29).
- Route: `/admin/dashboard/commerce/products/:id`.
- Breadcrumb: "Commerce" (opens #23), "Products" (opens #29), then the product name.
- Opens it: a row of #29, a line of the items of #27, a variant of #34, a product of #33, the best sellers and slow sellers of #23, the "Looked at now" list of #24, the product rows of #25, #41, #44, #45, #46, #47, #49 and #38, the phone page #66, a part of a set on this page.
- Opens from it: "Edit product", "Change the parts", "Change" (shown with) and "Translate" open #31; "Open in Stock" and the banner open #34 searched by the product or the SKU; "Orders with this product" opens #26 with the product chosen; an order row opens #27; a collection chip opens #33; a part of a set and a product shown with it open their own #30.
- Permission: `admin:dashboard:commerce:catalogue` shows the page and its changes; "Change the stock" needs `admin:dashboard:commerce:stock`.

## What it holds
Head: the name, the status pill, a stock pill ("N to sell", "N low", "N of M sold out", "Sold out", "Off the site: sold out"; grey "N to sell" when not live), and a store chip on All stores. Under the name: the second language name, the tagline, "A product of <store>, added <date>."

Action bar: Import / Export (#3), Ask Automation (#3), the plugin point `commerce:product:actions` ("a button of its own"), View on the site, Duplicate, a status button (Set as draft, Publish, or Bring back as draft), Edit product.

1. One banner, the most pressing first:
   - Draft: "This product is a draft. Buyers do not see it. It is in no search result and in no collection page." Button Publish; with no photo: "It has no photo yet, and a product needs one before it can go live." Button "Open the editor".
   - Archived: "It is off the site. Orders keep their lines and the stock numbers stay." Button "Bring back as draft".
   - Off the site: "Every variant is at 0 and the Stock rule "Take a sold out product off the site" is on. It stays Live here and comes back by itself when stock arrives." Button "Open the stock".
   - Sold out (red) or "N variants sold out: <names>" (amber): the next batch with what it brings and its day, or for a set the part that holds it back, or "Nothing is on its way.", then what buyers see until then (pre-order with its ship-by day, or "Sold out" with the email form and the count of buyers who wait). Button "Open the stock".
2. Main column:
   - **Variants**: the options and their values ("Glaze: Oat, Moss · Size: 250 ml, 350 ml", or "One variant, no options."), "Open in Stock". Columns: Variant (colour, name as a button, SKU, "N buyers wait"), Price (with the price before struck through), To sell (number and pill In stock, Low, Sold out), Held, Coming, Sold 30 d, a "Change the stock" button. Footer: "N variants, T to sell, H held by open orders. Stock worth X at cost." (a set: "Its stock is the stock of its parts.") and the sold-out answer ("Stops selling when sold out.", "When sold out, buyers leave their email: N buyers wait.", "Sold as a pre-order when sold out: ships by <day>, N pre-orders at most.").
   - **Parts of this set** (only for a set): "Sold as one product. An order takes the parts off the shelf." Each part: units, photo, name, SKU, price, "N to sell" (red when under the units of one set). Footer: "It can sell N now: what its parts allow. <part> holds it back." and the price rule (sum minus P%, or its own price against the sum). Link "Change the parts".
   - **Sales**: four figures (Units, 30 days "of N since the start"; Sales, 30 days "before shipping and tax"; Share of the store "of the units sold"; Sent back or refunded "of its orders in the last 30 days"), a bar a day for 30 days (today in the strong colour, "still counting", tooltip date and units), link "Orders with this product".
   - **Latest orders with it**: the 5 newest orders: number and age, buyer, what it took ("2 × Moss / 350 ml"), delivery pill, total. Empty: "Orders show here as they come in."
   - The plugin point `commerce:product:main`, for example **Reviews** of the plugin Product reviews: average stars and count, each review (buyer, stars, days ago, what was bought, text, the store's answer), "Answer" or "Change the answer", "Hide from the site" or "Show on the site". Empty: "No review yet. Buyers get an email 7 days after the parcel arrives."
   - **What happened**: the product log, newest first (created, photos added, units received, price lowered, published, edited, edited in the grid), then the plugin point `commerce:product:timeline` ("its own events, such as a price watch").
3. Side column:
   - **Custom fields**: every product field of the store (#56) with its value, then each record type picked on products with the record this product picks; an empty one reads "Not set" in grey. Link "Change" opens the editor. It follows a save in the editor and its Undo.
   - **Photos**: the main photo large with "Main", the others small; a press says where it shows. None: "No photo yet. A product needs one photo before it can go live. Add it in the editor."
   - **On the site**: Status ("Live on <host>"), Type, Address `/products/<slug>` with a copy button, Collections as chips (automatic ones with a bolt: "Automatic: it is here because it fits the rule"), or "In no collection. Buyers find it by search only.", Languages: each with "Complete", "1 text missing" or "No text yet", its state pill and a button (see Actions). Note: "A buyer whose language is not live sees the product in <main language>."
   - **Shown with this product**: up to 4 products with why ("Bought together 3 times", "Also in <collection>", "A best seller of the store", "Picked by hand"), price, link "Change".
   - **Money on one unit** (the cheapest variant): Price, "Tax inside the price, R%" (only when prices hold tax), "What it costs to make or buy", "<provider> fee, P% + F", "Mishka Cloud fee, P%" (only on Cloud), then "Left for the store" with its percent (green, or red under 0). Note: "The cost is yours to set for each variant in the editor; buyers never see it." ("Self-hosted: no fee to Mishka." first when not on Cloud).
   - **Shipping and tax**: Kind ("Physical, it ships"), Weight (one or "from to"), Ships from, Customs code, Tax ("Not taxed", "R% inside the price", or "Added at checkout, by address").
   - The plugin point `commerce:product:side` ("a card of its own, such as a supplier or a size chart").

## Tabs and filters
None. The page shows one product; the lists it holds are short and fixed (5 orders, 4 shown with, 6 stock changes in a variant drawer).

## Forms
**Change the stock** (drawer; submit "Save the stock"). The same form as on #34. Sub: "<product>, <variant> · <SKU> · N to sell now, H more held by open orders."

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| What happened | choice cards | yes | Add ("Units came in", default), Take away ("Units are gone"), Set to ("You counted the shelf"). |
| Units (Set to: "Units on the shelf to sell") | number, units | yes | Whole number ("A whole number is needed."); Add and Take away at least 1; at most 99,999; Add keeps the variant at 99,999 at most; Take away at most what is to sell; Set to differs from now ("That is the number it has now."). Help: "After this: N to sell." |
| Reason | select | no | Counted (default), Received, Damaged, Gift or sample, Correction. |
| Note for the log | text, up to 120 | no | "Optional, such as the batch or who counted". |

Save writes one stock move. Toast: "<product>, <variant>: +N, now M to sell." plus "Buyers can order it again." (from 0) or "It shows as sold out." (to 0), with Undo (a "Correction" move).

**Answer a review** (drawer, plugin Product reviews; submit "Publish the answer"): Your answer, text area of 4 rows, required, up to 400. Toast "Your answer is on the site."

## Actions
- Publish (head or banner): refused without a photo ("Add one photo first: a product without a photo cannot go live.") or a price ("Give it a price first."), with a link to #31. Toast "<name> is live on <host>." with Undo.
- Set as draft: confirm "Take <name> off the site?" "It becomes a draft. Buyers no longer find it; the open orders that hold it are still shipped." Toast with Undo.
- Bring back as draft (archived): toast "<name> is a draft again."
- Duplicate: confirm "Duplicate <name>?" "A draft copy with the same texts, options and prices. The stock starts at 0 and every SKU gets -COPY at its end, because a SKU belongs to one variant." Refused by the plan cap on Cloud. Toast with "Edit the copy" (opens #31 on the copy).
- View on the site: opens `<host>/products/<slug>` in a new tab; not live: "It is not on the site: the product is a draft."
- A variant name: a drawer with Stock (to sell, held, on the shelf, on its way, counts as low from, lasts about N days, when sold out, buyers who wait), Price and cost (price, price before, cost, margin before fees), For the parcel (SKU, barcode, weight), the latest 6 stock changes, and "Change the stock", "Open in Stock".
- Change the stock: opens the form; on a set: "A set has no stock of its own. Change the stock of its parts, listed under the variants."
- Language button: "Publish in <language>" (refused with no name in that language) or "Set as draft"; "Translate" when nothing is written opens #31. Toast with Undo.
- Copy the address: "The address is copied."
- Import / Export (#3), only this product: columns Handle, Name, Text, Variants, Prices, Stock, Photos, Collections, Search preview, When sold out, Parts of a set, Shown with, State in each language.
- Reviews (plugin): answer, change the answer, hide or show (with Undo; a hidden review's stars still count).
- Ask Automation: write the product text, write the search title and description, translate into the other languages, suggest tags and a collection; each comes back as a draft in #31.

## States
- Loading: skeleton cards while the product loads.
- Gone: "This product is gone. It was deleted, or the link points to a product that does not exist." Button "Back to products".
- Another store: "This product belongs to another store. <name> is a product of <store>. You are looking at <store>, so it is not shown or edited here."
- Status pills: Live, Draft, Archived (#29). Stock pills: In stock (green), Low (amber), Sold out (red). Language pills: Live (green), Draft (amber), Not translated yet (grey); the main language follows the product status.
- Store admin: only products of the store.
- All stores: a store chip in the head; money in the product's own store currency.

## Live
- `commerce:<store>:stock`: To sell, Held, Coming, the pills, the banner, the stock pill, "N buyers wait" and the parts of a set move by themselves.
- `commerce:<store>:plugins`: the reviews section, an action, a side card or a timeline line appears or leaves.
- The Live / Paused switch of #3 holds the page still.

## Rules
1. A product goes live only with a photo and a price above 0.
2. "To sell" is the shelf minus what open orders hold; "Held" is what open orders hold; "Coming" is the units of batches on their way.
3. A set has no stock of its own: it can sell the smallest of (to sell of a part / units in one set); the part that gives the smallest is named. An open order of a set holds its parts (quantity times the units in one set), so they show in Held of each part.
4. "Lasts about" is to sell divided by the units sold a day over 30 days, rounded down.
5. Left for the store = price minus the tax inside the price (only when prices hold tax) minus the cost minus the provider fee (percent plus fixed) minus the Mishka Cloud fee (only on Cloud); its percent is of the price without tax.
6. A language other than the main one goes live only with a name in that language; a buyer whose language is not live reads the main language.
7. A duplicate is a draft, its SKUs end in `-COPY`, its stock starts at 0, and it counts against the plan cap.
8. Taking a product off the site leaves its open orders to be shipped.

## Data
- Reads: `Product`, `ProductText`, `Variant`, `Photo`, `Bundle`, `Collection` and `CollectionRule`, `StockLevel`, `StockMove` (latest 6 a variant), `Batch` (next arrival), `BackInStockRequest` (count), `Order` and `OrderLine` (latest 5, units and sales of 30 days), `StoreProfile` (prices hold tax, rate, host, ships from); the provider fee from `mishka_pay`; refunds from `mishka_pay`; the Cloud fee from #63; the product log from Activity.
- Writes: `Product` (status), `ProductText` (state of a language), `StockMove`, a duplicate `Product` with `Variant` and `ProductText`.
- Aggregates: the 30 day units and sales in one aggregate of `OrderLine` by day; the share of the store from one store sum; waiters one count of `BackInStockRequest` by variant.

## How to build it
- Custom detail template of Commerce made of gervaz parts (#3): the variants, the parts of a set and the latest orders as small gervaz tables, the sales bars as a Commerce component.
- Each card loads with its own `assign_async`: product with variants and stock in one read, sales in one aggregate, orders in one read of 5, related in one read. The page makes about five queries.
- Change the stock: gervaz form in `:standard` mode in a drawer, action `:adjust` on `StockMove`, shared with #34.
- Installer events: `commerce:product:actions` (gets the product, returns buttons), `commerce:product:main` and `commerce:product:side` (get the product, return a card), `commerce:product:timeline` (returns lines). Publish fires `commerce:product:before_publish` (a plugin may refuse with a reason; a failing plugin refuses too) and `commerce:product:published`; a stock change fires `commerce:stock:before_move` and `commerce:stock:moved`. The reviews plugin reads `commerce:product:before_show`.
- Ask Automation starts a workflow of `MishkaAutomation` on the product (job names for text, search listing, translation, tags); absent when Automation is off (#22).
- Webhooks and Automation trigger events: `product.updated`, `stock.changed`.
- Tests: the banner order; publish refused without photo or price; duplicate SKUs and cap; set stock from its parts; stock form limits and undo; lasts-about and money-on-one-unit arithmetic; language publish needs a name; another store's product is not shown; live stock update; permission denied.

## Depends on
- #5; #8 and #9 for orders; #6 and #21 for provider fees; #16 for the Cloud fee and cap.
- Pages: #26, #27, #29, #31, #33, #34, #66.
- #22 for Ask Automation.

## Decisions taken in the design
- One banner only, the most pressing: draft, archived, off the site, sold out.
- The stock of a saved variant is changed here or on #34 by a move, never typed in the editor.
- Money on one unit uses the cheapest variant.
- "Shown with" shows 4 on this page; the editor holds up to 8.
- Reviews are a plugin card on `commerce:product:main`, not part of Commerce.
- Duplicate makes a draft with `-COPY` SKUs and 0 stock.
- Open: #3 lists only the stock topic for this page; the sales card and latest orders would also follow `commerce:<store>:orders`.

## Done when
- [ ] Variants, stock, held, coming and sold numbers match #29 and #34.
- [ ] The banner shows the most pressing state with the right button.
- [ ] Publish is refused without a photo or a price; Set as draft asks first and can be undone.
- [ ] Duplicate makes a draft with `-COPY` SKUs and stock 0.
- [ ] Change the stock checks its limits, writes a move and can be undone.
- [ ] A language is published only with a name in that language.
- [ ] A product of another store shows the "another store" state.
- [ ] A plugin adds an action, a main card, a side card and timeline lines; switched off, none shows.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
