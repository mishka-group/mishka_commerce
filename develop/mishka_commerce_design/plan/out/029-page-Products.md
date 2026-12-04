Page: Products: what the store sells, as a table or a gallery
---
Part of #5, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner and the shop manager see everything the store sells, with its status, its stock, its price, its collections and its sales of the last 30 days. They find a product by name, SKU or option, see what runs low, put many products live or into a collection at once, change prices and shelf counts in a grid, and bring products in from a file or another shop. It is the product list of the shop platforms people know, with the bulk editor and the stock in the same place.

## Where it sits
- Menu: "Commerce", entry "Products", with a count (#3). Under it: Collections #32, Stock #34.
- Route: `/admin/dashboard/commerce/products`. Tab, collection, type, sort, search, view and mark are kept in the URL.
- Breadcrumb: "Commerce" (opens #23), then "Products".
- Opens it: the menu, "All products" of the best sellers on #23, the products link of #24, Collections #32 (the products in no collection), Tax #37, Languages and currencies #39, the products meter of #63, the phone pages #64 and #66.
- Opens from it: a row or a gallery card opens #30 (`/admin/dashboard/commerce/products/:id`); "New product" opens #31 with an empty product; WooCommerce import opens the Migration plugin; "See the plans" explains the cap and points to #63.
- Permission: `admin:dashboard:commerce:catalogue` shows the page and every change on it.

## What it holds
1. All stores banner, only for a master on All stores: "All 3 stores. Each product belongs to one store and is priced in the money of that store." (the store count is counted).
2. Plan banner, only on Mishka Cloud when the plan of the store caps its products: "<plan> plan: N of M products", a bar, "K places left. Drafts and archived products count too. On your own server there is no cap." When full it turns red: "The plan is full. A new product needs a free place or the Hosted store plan." Button "See the plans".
3. Five stat tiles. A number slides when it changes.
   - Live products, with "N drafts not on the site" or "no drafts".
   - Variants of the live products: "each has its own SKU and stock".
   - Low or sold out: variants of live products that are low or sold out, with "N variants sold out" or "nothing is sold out" (red when one is sold out, amber otherwise).
   - Units sold, 30 days, with the sales of the live products "before shipping and tax" ("in USD" on All stores).
   - Collections: their count, with "N live products in none" or "every live product is in one".
4. Saved views, then the status tabs with counts.
5. Toolbar: search "Search a name, SKU or option…", Collection select, Type select, Sort select, the plugin points `commerce:products:filters` ("a filter of its own") and `commerce:io:sources` ("a source or a format for Import / Export, such as a WooCommerce shop or an ERP"), "Edit in a grid", and the Table / Grid switch.
6. Mark banner when a view of a mark is on, with its sentence and "Show every product":
   - Buyers wait: "Only products with a sold out variant that buyers left their email for. Receive a batch on the Stock page and the CMS mailer tells them it is back."
   - Sets: "Only products that are a set of other products. A set can sell what its parts allow, and an order takes the parts off the shelf."
7. Bulk bar, when rows are ticked (table view only): "N selected", "L live, D draft", Set live, Set as draft, Add to a collection, Archive (on the Archived tab: "Bring back as draft"), and a close button.
8. The table. Columns in order: tick box, Product, Status, Stock, Price, Collections, Store (All stores only), the plugin point `commerce:products:columns` (for example "Stars" of the plugin Product reviews: average and count), Sold, 30 days.
   - Product: the main photo, the name as a link, then a small line: the name in the second language when there is one, "a set" (tooltip lists the parts), "N buyers wait" (tooltip: the CMS mailer writes to them when stock arrives), and "N variants · type · tagline".
   - Stock: "N to sell" (the sum of the variants), one small bar per variant (green, amber low, red sold out, tooltip "variant: N"), and a note: "all in stock", "N low", "N of M sold out", "sold out", "not on the site" (draft), "off the site: sold out". A set reads "what its parts allow", "its parts run low" or "a part is sold out".
   - Price: one price, or "low to high" when the variants differ, in the store currency.
   - Collections: up to two chips, or one chip and "+N", or "in none".
   - Sold, 30 days: units, with the sales amount under it.
9. Gallery view (Grid): one card a product with the main photo, the status pill, up to five colour dots of the variants, name, the small line, price and the stock note. The card opens #30.
10. Bulk edit grid, when "Edit in a grid" is on (see Forms).
11. Footer: "Showing N of M products." or "Showing N of the M products that match." then "The store has P products and V variants in all." ("The 3 stores have" on All stores), and "Show more products" (12 more each press).

## Tabs and filters
- Tabs: All (every product not archived), Live, Draft, Low stock (live with a low or sold out variant), Sold out (live with every variant sold out), Archived.
- Search: name, second language name, tagline, type, every SKU and every variant name, case insensitive. A search belongs to its store: after a store switch it starts empty.
- Collection: "Every collection", each collection of the store (on All stores with its store), "In no collection".
- Type: "Every type", then the types the products use.
- Sort: Best selling first (default), Newest first, Name A to Z, Least stock first, Price low to high (on All stores compared in USD).
- Ready saved views: "Every product", "Live, in no collection", "Running low, least stock first", "Drafts, newest first", "Buyers wait for it", "Sets". A ready view with no row is not shown. "Save this view" as in #3.
- All filters combine. A change of tab, collection or type shows a short loading state; a tab change clears the ticks.

## Forms
**Import products** (one standard form in a drawer; submit "Import", busy "Reading the file…"). Sub text: "Into <store>. A row of the file is one variant; rows with the same handle become one product."

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Where the file comes from | choice cards | yes | A CSV file (the Commerce format), Shopify export (`products_export.csv`), WooCommerce (through the Migration plugin; "Needs Mishka Migration, which is off" when it is off). |
| File | file, up to 80 | yes, for CSV and Shopify | A file from this computer. |
| WooCommerce note | info | | On: products, variants, photos and old addresses with a redirect each, run as a job. Off: switch it on in Extend #58. |
| Import as drafts | toggle | no | On. "Nothing goes on the site before you look at it." |
| Update products with the same SKU | toggle | no | Off. "Off skips them and says so." |

Import adds the new products up to the free places of the plan, as drafts or live, then opens the Draft tab (or All) sorted by newest. Toast: "N products imported from <file> as drafts: <names>." plus "K left out: the <plan> plan is full." and "N products of the file have a known SKU and were skipped (or updated)." Nothing new: "Nothing was added." WooCommerce hands over to the Migration plugin with the shop picked.

**Add to a collection** (drawer; submit "Add"). Sub: "N products of <store>. Automatic collections fill themselves, so only the ones kept by hand are listed."

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Collection | select | yes | Collections of the store kept by hand: "name · N products". |

Save adds the ticked products not in it yet. Toast "N products added to <collection>." with Undo; "They are in <collection> already." when none is new.

**Edit in a grid** (a grid in place of the table; Save writes all at once). It takes the ticked rows, or the rows shown when none is ticked. One line a variant. Columns: Product (name on the first line of a product), Variant (name and SKU), Store (All stores), Price (with the currency), Price before ("the site shows it struck through"), On the shelf (with "N held" by open orders), Status (on the first line of a product: Live, Draft, Archived), then the plugin point `commerce:products:grid_columns` ("such as the cost, a supplier price or a field of its own").

| Cell | Kind | Rule |
|---|---|---|
| Price | decimal | Above 0; no more decimals than the currency has ("needs a whole price, because JPY has no decimals"). A set priced by its parts shows its price, not a cell. |
| Price before | decimal | Empty, or higher than the price. |
| On the shelf | whole number | 0 to 99,999; never under what open orders hold. A set shows "N, from its parts", not a cell. |
| Status | select | Live needs a photo and a price. |

A changed cell is marked, a wrong one is red. The bar reads "N changes in P products, K cells to fix. Nothing is saved yet." Save with a wrong cell: "N cells need a look. The first: <product, variant> <reason>. Nothing is saved yet." Save writes prices and status on the product, each shelf change as a stock move with reason "Counted" and note "Edited in the grid of Products", a product log line, and moves the sets priced by their parts. Toast: "N changes saved in P products. V variants got a line in the log of Stock." with one Undo (the stock comes back by a "Correction" move). Cancel with changes asks "Leave the grid?" ("Leave without saving", "Keep editing").

## Actions
- Press a row name or a card: opens #30.
- New product: opens #31 empty. When the plan is full it opens the plan explanation instead ("The <plan> plan holds M products ... The plan is changed on Plan and usage.").
- Import: opens the Import form; on All stores it says "Pick one store first: a file is imported into one store."
- Import / Export (#3), export only here: rows Everything, What the filters show, The ticked rows; columns Handle, Name, Variant, SKU, Price, Compare-at price, Cost, Stock, Weight, Status, Collections, Tags, When sold out, Parts of a set, Shown with, State in each language. One row for each variant.
- Set live (bulk): products without a photo or a price stay drafts and are named: "Left as drafts: <name> (no photo). A product needs a photo and a price to go live." Toast "N products are live now. Buyers can see them." with Undo.
- Set as draft (bulk): "Hidden from the site, kept in the admin." with Undo.
- Archive (bulk): confirm "Archive N products?" "They leave the site and the lists. Orders keep their lines, the stock numbers stay, and you can bring them back from the Archived tab." Toast "Off the site and out of the lists." with Undo. On the Archived tab the button is "Bring back as draft".
- Add to a collection (bulk): refused when the ticked products belong to more than one store, or the store has no collection kept by hand.
- Show more products: adds 12.

## States
- Loading: placeholder rows while the tab, collection or type changes.
- Nothing found: "No product matches". With a search: "Nothing fits "text". Try part of a name, a SKU like <a SKU of the store> or an option like Moss." Without: "No product is in this state, collection and type." Button "Show every product" clears search, tab, collection, type and mark.
- Archived tab empty: "Nothing is archived", "A product you archive leaves the site and waits here."
- Empty store: the empty state of #3 with New product.
- Status pills: Live (green), Draft (amber), Archived (grey).
- Store admin: one store, no Store column.
- All stores: Store column, each price in its store's money, the 30 day sales tile in USD, collection names carry their store. Import is refused; bulk changes act on each product in its store.

## Live
- `commerce:<store>:stock`: the Stock cells, bars and notes, the "Low or sold out" tile, the Low stock and Sold out tabs and "N buyers wait" move by themselves.
- `commerce:<store>:plugins`: a plugin column, filter, grid column or import source appears or leaves.
- The Live / Paused switch of #3 holds the list still.

## Rules
1. A product goes live only with at least one photo and a price above 0, from the bulk bar, the grid, #30 and #31 alike.
2. "To sell" is the shelf minus what open orders hold. The shelf can never be set under what open orders hold.
3. A set has no stock of its own: what it can sell is the smallest of (to sell of a part / units of that part in one set). An open order of a set holds its parts, quantity times the units of each part.
4. Low means to sell is at or under the low mark of the variant (5 unless Stock #34 sets another); sold out means 0 to sell. Only live products count in Low stock, Sold out and the tiles.
5. With the Stock rule "Take a sold out product off the site" on, a live product with 0 to sell on every variant is hidden from the site; its status stays Live.
6. On Mishka Cloud the plan caps products of a store; drafts and archived products count. Import and New product stop at the cap. On a store's own server there is no cap.
7. A collection belongs to one store: products of two stores are never added to one collection.
8. Archive keeps order lines and stock numbers; archived products leave the site and every list but the Archived tab.
9. "N buyers wait" counts open "tell me when it is back" requests on variants with 0 to sell, only for live products whose sold-out answer is "Let buyers leave their email".

## Data
- Reads: `Product` (name, status, type, tagline, inserted_at, site_id), `ProductText` (second language name), `Variant` (SKU, name, price, compare-at, cost), `Photo` (count), `Bundle` (parts), `Collection` and `CollectionRule`, `StockLevel`, `BackInStockRequest`, `OrderLine` (units and sales of 30 days), `SavedView`; the plan cap from #63.
- Writes: `Product` (status), `Variant` (price, compare-at), `StockMove` (grid shelf changes), the hand list of a `Collection`, `SavedView`; import creates `Product`, `Variant`, `ProductText`, `Photo`.
- Aggregates: tab counts and the five tiles in one grouped aggregate over `Product` with `StockLevel`; "Sold, 30 days" as one aggregate of `OrderLine` by product; waiters as one count of `BackInStockRequest` by product.

## How to build it
- gervaz table on `Product` with tabs and counts, filters as read arguments, row ticks and bulk actions, a switch between the table and the MediaGallery template, `pagination` `:load_more` of 12, `url_sync` bidirectional, `realtime` on the stock topic. One read `:list_for_admin` loads variants, stock, collections and the 30 day units in one query; tiles and tab counts in a second async grouped read.
- The bulk edit grid, saved views and export wait for #19. Export and import run as Oban jobs and tell the admin with `MishkaCmsCore.Notify.deliver/2`; a long import is listed in Activity.
- Installer events: `commerce:products:filters` (gets the filter values, returns filter definitions), `commerce:products:columns` (gets the row, returns a cell), `commerce:products:grid_columns` (gets the variant, returns a cell and its check), `commerce:io:sources` (returns a source or format), `commerce:io:before_import` and `commerce:io:before_export` (may change or stop the rows with a reason). A status change fires `commerce:product:before_publish` before going live (a plugin may refuse, and a failing plugin refuses too) and `commerce:product:published`; grid stock changes fire `commerce:stock:before_move` and `commerce:stock:moved`.
- Webhooks and Automation trigger events: `product.created`, `product.updated`, `stock.changed`.
- Tests: each tab count against known products; filters combined; search by SKU and second language name; bulk live skips products without photo or price; archive and undo; Add to a collection refused across stores; grid checks (price, decimals, price before, shelf under held, set cells fixed) and one Undo; import with drafts, known SKUs and the plan cap; All stores column; tenant isolation; permission denied.

## Depends on
- #5; #4 for the extension skeleton.
- Pages: #23, #24, #30, #31, #32, #34, #37, #39, #58, #63, #64, #66.
- #19 (bulk edit grid, saved views, export), #16 for the plan cap on Mishka Cloud.

## Decisions taken in the design
- Table and gallery are one list with a switch, not two pages.
- "Buyers wait" and "Sets" are marks reached by saved views, not tabs.
- The grid edits only price, price before, shelf and status; everything else is in #31.
- Bulk "Set live" goes on with the products that can and names the ones it left.
- Paging adds 12 rows per press, not infinite scroll.
- Import is its own form with three sources; the shared Import / Export form is export only here.
- The count beside "Products" in the menu is the live products of the stores in view (one aggregate, the same number as the "Live" tab).
- Open: the Products list has no "Ask Automation" button; One product and the editor have it.

## Done when
- [ ] The five tiles and the tab counts are right and change with the stock without a reload.
- [ ] Tabs, search, collection, type, sort and view combine and stay in the URL.
- [ ] Set live leaves products without a photo or a price as drafts and names them.
- [ ] The grid refuses a wrong cell, saves every change at once and undoes them all.
- [ ] Import adds drafts, skips known SKUs and stops at the plan cap on Mishka Cloud.
- [ ] A master on All stores sees the Store column and cannot import without picking a store.
- [ ] A plugin adds a column, a filter, a grid column and an import source; switched off, none shows.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
