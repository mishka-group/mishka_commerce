Page: One collection: one collection, its rules and its products
---
Part of #5, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The catalogue team opens one collection to change what is in it and how the site shows it. For a collection kept by hand they add products, take them out and set their order; for an automatic one they add and remove rules and see which products almost fit. On the side they set the menu, the home page and hidden switches, the names per language, and see what the products of the collection sold in 30 days. It is the collection editor of the shop platforms people know, with "just outside" added so a rule is easy to tune.

## Where it sits
- Menu: no entry of its own; it lights "Products" then "Collections".
- Route: `/admin/dashboard/commerce/collections/:id`.
- Breadcrumb: "Commerce" (#23), "Products" (#29), "Collections" (#32), then the name of the collection.
- Opens it: a card of #32; the toast after New collection on #32.
- Opens from it: a product row and a "Just outside" line open #30; "Back to collections" and the delete toast open #32.
- Permission: `admin:dashboard:commerce:catalogue` shows the page and allows every change on it.

## What it holds
1. Head: the name, a line "<line under the name> A collection of <store>, made <date>." ("made today" for a new one), then pills: kind (Kept by hand or Automatic), site (On the site, or Hidden), a plugin chip when its rule uses a plugin field ("Product reviews", tooltip "Its rule uses a field of this plugin"), and the store name on All stores.
2. Action bar: Export (one record), "View on the site", "Names and note", and the main button "Add products" (by hand) or "Add a rule" (automatic).
3. Left column:
   - Card "Rules" (automatic only). Sub line: "It fits N of the M live products of the store. Only live products are checked." A switch of two: "Fits every rule" and "Fits one of them". One row per rule: the rule in words, the plugin mark for a plugin field, "N fit" (live products of the store that fit this rule alone, or "Product reviews is off"), and a cross to remove it.
   - "Just outside" box inside the Rules card, only when the match is "every rule": up to 4 live products that miss exactly one rule, each with the rule it misses ("misses: price is under $40 (from $46)", or the rating it has).
   - Card "Products in it". Sub line by kind (see Actions). A sort select on the right. Rows in order, columns: place number, photo tile, name (a link, with "N variants · tagline" under it), Price, stock line, Status pill, row buttons. The stock line reads "N to sell", ", M sold out", or "not shown, a draft", "not shown, archived", "not shown, sold out". A product that is not live is dimmed. Footer: "N products, M shown on the site." plus "A draft waits here and shows once it is live." when they differ.
   - Card "Delete this collection" (red border): "Its page leaves the site and its address answers "not found". The products stay as they are." and the button "Delete collection".
4. Right column:
   - Card "On the site": Address (`/collections/<handle>`) with a copy button, then three switches with notes: "Show in the menu" ("An entry in the menu of <host>."), "Show on the home page" ("A row of its first products, in the block "Collections" of the page builder."), "Hidden" ("No page, no menu entry. The collection waits in the admin.").
   - Card "Names": one line per language of the store with the name, or "No name yet" in amber; under it the line under the name or "No line under the name yet."; an Edit button.
   - Card "Sales, 30 days": two tiles, Units (of its products) and Sales (before shipping and tax), then the four products that sold most with a bar against the first and the units.
   - The plugin point `commerce:collection:side`: a card of its own, such as a banner or a sale timer.

## Tabs and filters
- No tabs, no filters, no search.
- Sort of the products: By hand (only for a collection kept by hand), Best selling first, Newest first, Price low to high, Price high to low, Name A to Z. Default: By hand for one by hand, Best selling first for an automatic one. The choice is saved on the collection and is the order of the site.

## Forms
**Add products** (standard form in a drawer; submit "Add"). Sub: "They go to the end of the list. Move them with the arrows."

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Products of <store> | multi select | yes | Products of the store not archived and not in it yet; a draft says "(draft)". "Pick at least one." |

Save adds them at the end. Toast: "N products added to <name>."

**Add a rule** (standard form in a drawer; submit "Add the rule"). Sub: "To <name>." and "A product is in when it fits every rule." or "...one of the rules."

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Rule | select | yes | The same seven kinds as New collection on #32. |
| Value | text, up to 40 | yes, except Not sold out | "An amount, a word or a number of stars". Same checks as #32: "This is needed.", "A price above 0 is needed.", "<currency> has no decimals.", "Between 1 and 5 stars.". Help: "The rule "Not sold out" needs no value." |

Save adds the rule and fills the list again. The same rule twice is refused with "The collection has this rule already." (no change). Toast: "The rule is added. The list filled itself again."

**Names and note** (standard form in a drawer; submit "Save"). Sub: "What the site shows above the products of this collection."

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Name in <main language> | text, up to 40 | yes | Unique in the store: "A collection has this name already." |
| Name in <other language> | text, up to 40 | no | "Empty shows the other name". |
| Line under the name | text area, 2 rows, up to 140 | no | |

Toast: "Saved. The site shows the new texts."

## Actions
- Add products: opens the form; when every product is in already: "Every product of <store> is in this collection already."
- Add a rule: opens the form.
- Fits every rule / Fits one of them: saved at once, the list fills again.
- Remove a rule (cross): removed at once, toast "The rule is removed. The list filled itself again." with Undo. The last rule cannot go: "An automatic collection needs one rule. Add another rule first, or delete the collection."
- Arrows on a row (by hand and sort By hand only): move a product one place; at the ends "It is already first in this collection." or "...last...".
- Cross on a row (by hand only): "<product> is out of <name>." with Undo. For an automatic one the sub line says "Filled by the rules. To take a product out, change the rules or the product."
- Sort select: saved at once. A collection by hand sorted otherwise says "Sorted for you. Pick "By hand" to order them yourself." and shows no arrows.
- Switches: Show in the menu and Show on the home page also turn Hidden off; each change gives an info toast ("<name> is in the menu now.", "It left the home page.", "<name> is hidden from the site." and so on). No Undo: press again.
- View on the site: opens `<host>/collections/<handle>` in a new tab; when hidden it says "It is hidden, so the site has no page for it now."
- Copy the address: copies the full address, toast "The address is copied."
- Delete collection: a confirm "Delete <name>?" with "The page of the collection leaves the site (and its entry leaves the menu). The N products in it stay as they are.", button "Delete" in red. Toast "<name> is deleted." with "Back to collections" and Undo.
- Export: this collection, columns Handle, Name, Rule, Products in order, Search preview.

## States
- Loading: skeleton cards while the collection loads.
- Gone: "This collection is gone" with "It was deleted, or the link points to a collection that does not exist. The list holds every collection of the store." and "Back to collections".
- Another store: "This collection belongs to another store" with "<name> is a collection of <store>. You are looking at <current store>, so it is not shown or edited here."
- No products: automatic "No product fits the rules" ("Loosen a rule, or add one with "fits one of them"."); by hand "No product yet" ("Add the products this page should list.") with the main button.
- Pills: Kept by hand (grey), Automatic (blue), On the site (green), Hidden (grey); product Status pills as on #29.
- All stores: the page shows one collection of any store with its store chip; all changes act in that store.

## Live
- `commerce:<store>:stock`: a product that sells out or comes back leaves or joins a "Not sold out" rule, moves the counts, "N fit" and the stock lines.
- `commerce:<store>:orders`: the Sales card.
- `commerce:<store>:plugins`: the rating rule and the "Product reviews is off" line.

## Rules
1. Only live products of the store are checked by the rules; drafts and archived products are never in an automatic collection.
2. A collection by hand may hold a draft; it is not shown on the site until it is live.
3. An automatic collection has at least one rule. The same rule cannot be added twice.
4. "Just outside" lists only products that miss exactly one rule, at most four, and only with the match "every rule".
5. The address is made from the name in the store's main language and answers "not found" after a delete.
6. Hidden means no page and no menu entry. Turning on the menu or the home page turns Hidden off.
7. Delete never touches the products. Undo brings the collection back with its products, rules, switches and address.
8. Units and Sales count the last 30 days of the products in it, before shipping and tax.

## Data
- Reads: `Collection`, `CollectionRule`, `Product`, `Variant`, `ProductText` (names), `Photo`, `StockLevel` (to sell, sold out), `OrderLine` (30 days).
- Writes: `Collection` (items and their order, match, sort, menu, home, hidden, names, note, deleted), `CollectionRule` (add, remove).
- Aggregates: per rule a count of fitting live products; units and sales of 30 days in one grouped aggregate over `OrderLine` by product.

## How to build it
- Detail page: a gervaz form in `:standard` mode for names and note in a drawer; "Products in it" is a gervaz table on the products of the collection with row actions; the rules are a key list of the form. Drag to reorder waits for #19; arrows until then.
- Loads: one read of the collection with rules and products (stock and price in the same query), one async aggregate for the per rule counts and "just outside", one async read for the Sales card. Products stream into the table.
- Installer events: `commerce:collection:side` (gets the collection and the store, returns a card). Rules of a plugin come through `commerce:collections:rules` of #32. After a change: `commerce:collection:updated`; after delete: `commerce:collection:deleted`.
- Tests: add products (none left, drafts marked); move up and down and the ends; take out and Undo; each rule kind and checks; duplicate rule; last rule cannot go; every/one match; just outside with one miss only; sort saved; switches turn Hidden off; delete and Undo; gone and other store states; tenant isolation; permission denied.

## Depends on
- #5; pages #32, #29, #30.
- #19 (drag to reorder, a read mode of a form), #20 (menu of the site, page builder block "Collections").

## Decisions taken in the design
- A product leaves an automatic collection only by a change of the rules or of the product, never by hand.
- "Just outside" shows near misses so a rule can be tuned without guessing.
- The sort of a collection is also the order on the site; by hand is a sort choice.
- Names are kept for two languages of the store.
- Delete has Undo instead of a typed confirmation.
- Open: a store with more than two languages (the form has two name fields).
- Open: whether the address changes when the main name changes (redirect from the old one).

## Done when
- [ ] A collection by hand adds, moves and takes out products, with Undo where shown.
- [ ] An automatic collection adds and removes rules, switches every or one, and fills itself again each time.
- [ ] "Just outside" names the rule a product misses.
- [ ] The three switches change the site and the menu, and the address copies.
- [ ] Delete removes the page and keeps the products; Undo brings it back.
- [ ] The gone and other store states show and offer the list.
- [ ] A plugin card shows in `commerce:collection:side`; switched off, it leaves.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
