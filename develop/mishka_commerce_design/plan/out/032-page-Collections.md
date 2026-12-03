Page: Collections: groups of products, picked by hand or by a rule
---
Part of #5, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner and the catalogue team keep the collections of a store: pages of the site that list some of its products. A collection is kept by hand (a person picks the products and their order) or filled by a rule (every live product that fits is in it). Here they see every collection as a card, make a new one, find the live products that sit in no collection, and set the order of the collections in the menu of the site. It is the collections list of the shop platforms people know, with the menu order on the same page.

## Where it sits
- Menu: "Commerce", entry "Products", under it "Collections". No count on the entry.
- Route: `/admin/dashboard/commerce/collections`. Tab and search are kept in the URL.
- Breadcrumb: "Commerce" (opens #23), "Products" (opens #29), then "Collections".
- Opens it: the menu; "Back to collections" and the delete toast of #33.
- Opens from it: a card opens #33 (`/admin/dashboard/commerce/collections/:id`); the toast after New collection opens the new one in #33; the button "N products in no collection" opens #29 filtered to products in no collection (or #29 unfiltered when every product has one); the Rating toast opens #58.
- Permission: `admin:dashboard:commerce:catalogue` shows the page and allows every change on it.

## What it holds
1. All stores banner, only for a master on All stores: "All 3 stores. A collection belongs to one store; its name is on each card." (the store count is counted).
2. Four stat tiles. A number slides when it changes.
   - Collections: every collection of the store. Under it "N hidden from the site" or "all on the site".
   - Kept by hand: collections of kind manual. Under it "you pick and order them".
   - Automatic: collections of kind rule. Under it "a rule fills them".
   - Live products in none: live products that are in no collection. Under it "found by search only" (amber tile) or "every product has a page to be found on" (green tile).
3. One card with the tabs, a toolbar and the cards:
   - Tabs with counts (see Tabs and filters).
   - Toolbar: search "Search a collection…" and on the right "N collections shown.".
   - A grid of collection cards, 6 at first. Each card, top to bottom:
     - four small tiles: the colour and icon of the first four products (an empty tile shows a plus);
     - the name, and the name in the second language of the store when it has one;
     - the kind pill (Kept by hand or Automatic) and "N products";
     - one line: the rules in words for an automatic one (for example "Price is under $40 and not sold out", joined by "and" or "or" as the match says), the line under the name for one by hand, or "Picked by hand";
     - chips: the store name (All stores only); "Hidden", or "In the menu" and "On the home page", or "By its address only" when it is in neither; for one by hand "N drafts" and "N archived"; "No <language> name" when the second name is empty; the plugin name when the rule uses a plugin field ("Product reviews"), or "Product reviews is off: nothing fits" when that plugin is off in the store.
     - A hidden collection is drawn dimmed.
   - Footer when more cards exist: "Showing N of M." and "Show more" (6 more each press).
4. Card "What a rule can look at": "An automatic collection checks every live product against its rules, each time something changes." Chips, each shows a short explanation when pressed:
   - Price: under or over an amount. The lowest price of the variants counts.
   - Option of a variant: in when one of its variants has the value.
   - Name or tagline: contains a word.
   - Type: the type given to the product in its editor.
   - Stock: only products that are not sold out.
   - The plugin point `commerce:collections:rules`: a plugin adds a rule field (for example "Rating" of the plugin Product reviews, "is at least a number of stars"). It shows only when the plugin is on.
5. Card "In the menu of the site": "The order buyers see. The arrows move a collection." One row per collection that is in the menu and not hidden: its place number, name, "N products" shown on the site, and up and down arrows.

## Tabs and filters
- Tabs: All; Kept by hand; Automatic; Hidden. Each counts the collections of the store in it.
- Search: matches the name, the second-language name and the line under the name, case insensitive. A search belongs to its store: after a store switch it starts empty.
- Sort: fixed, the order the collections were made.
- No saved views on this page.

## Forms
**New collection** (one standard form in a drawer; submit "Create the collection"). Sub text: "For <store>. A collection is a page of the site that lists some of the products."

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Name | text, up to 40 | yes | Unique in the store, case insensitive: "A collection has this name already." Such as "New this winter". |
| Name in <second language> | text, up to 40 | no | "Empty shows the first name". |
| How it is filled | choice cards | yes | By hand (default): "You pick the products and their order". By a rule: "Every product that fits is in it". |
| Products | multi select | no | Only for By hand. The products of the store that are not archived. "You can add more later. A draft product waits in it and shows once it is live." |
| Rule | select | yes | Only for By a rule. Price is under (default), Price is over, A variant has the option, Name or tagline contains, Type is, Not sold out, Rating is at least (Product reviews). |
| Value | text, up to 40 | yes, except Not sold out | Only for By a rule. Empty: "This is needed.". Price: above 0, "A price above 0 is needed."; a currency with no decimals refuses them: "JPY has no decimals.". Rating: "Between 1 and 5 stars.". Not sold out: "This rule needs no value.". Otherwise: "More rules can be added on the page of the collection." |
| Show in the menu of the site | toggle | no | On. "Off keeps it reachable by its address and from blocks of the page builder." |

Save makes the collection in the store: by hand with the picked products in that order and sort "By hand"; by a rule with one rule, match "every rule" and sort "Best selling first", filled at once. Toast: "<name> is created." plus " It filled itself." for a rule, with the link "Open it" to #33.

## Actions
- Press a card: opens #33 with that collection.
- New collection: opens the form. On All stores it does not open and says "Pick one store first: a collection belongs to one store."
- "N products in no collection": opens #29 on that filter.
- Arrows in the menu card: move a collection one place up or down; the order is saved for the store at once. At the ends: "It is already first in the menu." or "It is already last in the menu.". No confirm.
- Show more: 6 more cards.
- Import / Export (#3): columns Handle, Name, Kind, Rule, Products, Shown in the shop; an import finds a row by Handle or Id.

## States
- Loading: skeleton cards while the first read runs and after a tab change.
- Nothing found: "No collection matches". With a search: "Nothing fits "text"." Without: "No collection is of this kind yet." Button "Show every collection" clears the search and the tab.
- Empty store: the empty state of #3 with New collection.
- Kind pills: Kept by hand (grey), Automatic (blue).
- Menu card empty: "No collection is in the menu. Turn on "Show in the menu" on the page of a collection."
- Store admin: one store, no store chip.
- All stores: the banner, a store chip on each card, tile and tab counts over every store; New collection asks for one store; the menu card says "Pick one store to see and order its menu." and "Each store has its own menu."

## Live
- `commerce:<store>:stock`: a variant that sells out or comes back changes the automatic collections with the rule Not sold out, their counts and the tile "Live products in none".
- `commerce:<store>:plugins`: the Rating field and the plugin chips appear or change when Product reviews is switched.
- The Live / Paused switch of #3 holds the page still.

## Rules
1. A collection belongs to one store. Its products are products of that store only.
2. Names are unique in a store, case insensitive, up to 40 characters.
3. An automatic collection holds only live products. A draft or archived product is never in it.
4. With several rules, "every rule" means all must fit and "one of them" means one is enough.
5. Price rules look at the lowest price of the variants. A price rule needs a value above 0 in the store's currency.
6. A rule on a plugin field fits no product while that plugin is off in the store.
7. "Live products in none" counts live products that are in no collection of either kind.
8. The menu card lists only collections with "Show in the menu" on and not hidden, in the store's menu order.

## Data
- Reads: `Collection` (name, texts per language, kind, match, sort, menu, home, hidden, menu position, note, site_id), `CollectionRule`, `Product` and `Variant` (status, price, options, type, photos for the tiles), `StockLevel` (for Not sold out).
- Writes: `Collection` and `CollectionRule` (create), `Collection` menu position.
- Aggregates: the four tiles and the tab counts in one grouped aggregate over `Collection` by kind and hidden; the product count of each card in the same read; "Live products in none" as one count on `Product`.

## How to build it
- gervaz table on `Collection` with the MediaGallery template (one card a collection), tabs with counts, search filter, `pagination` `:load_more` of 6, `url_sync` bidirectional, `realtime` on the stock and plugins topics. Rows by stream, read async. The tiles above the table wait for head cards of #19; until then a small Commerce component.
- One read `:list_for_admin` loads each collection with its first four products and its count. The count of an automatic collection comes from its rules as one Ash filter over `Product`; see Decisions for how it stays one read.
- New collection: gervaz form in `:standard` mode in a drawer, action `:create` on `Collection`; the Products, Rule and Value fields follow "How it is filled".
- The menu card is a custom template on the same read; the arrows call `:move_in_menu`. Drag to reorder waits for #19.
- Installer events: `commerce:collections:rules` (a plugin gets the store and returns rule fields: key, label, value kind, its check and the filter that matches a product). After create: `commerce:collection:created`.
- Tests: tile and tab counts against known collections; name unique per store; each rule kind and its value checks, the no decimals currency; an automatic collection fills itself and drops a product that sells out; Rating rule fits nothing with the plugin off; menu order up and down and the ends; search by second name; New collection refused on All stores; store isolation; permission denied.

## Depends on
- #5; #4 for the skeleton.
- Pages: #29, #30, #31, #33, #58.
- #19 (MediaGallery cards, head cards, drag to reorder), #20 (the menu of the site and the page builder block "Collections").

## Decisions taken in the design
- Two kinds only: by hand and by a rule. A rule collection checks every live product each time something changes.
- The first rule is chosen in the New collection form; more rules are added on #33.
- The rule fields are Price, Option, Name or tagline, Type and Stock; others come from plugins.
- Cards, not a table, six a press.
- The menu order of the site is set on this page with arrows, not in the page builder.
- A collection that is in no menu and not on the home page is still reachable by its address.
- Open: keep the membership of automatic collections in a table refreshed by an Oban job on a product or stock change, or compute it on read; the list needs every count in one read.
- Open: #3 has no live topic for product changes, which also move automatic collections.

## Done when
- [ ] The four tiles and the tab counts are right and slide when they change.
- [ ] New collection by hand and by a rule work, check every field and fill a rule collection at once.
- [ ] A product that sells out leaves a "Not sold out" collection without a reload.
- [ ] The menu arrows change the order of the menu of the site.
- [ ] "N products in no collection" opens Products on that filter with the same number.
- [ ] A master on All stores sees store chips and cannot make a collection without a store.
- [ ] Product reviews adds the Rating field; switched off, the field leaves and its collections show the warning chip.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
