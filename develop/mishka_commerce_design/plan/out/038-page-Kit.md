Page: Storefront: the shop blocks for the page builder, search, feeds and policy pages
---
Part of #7, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner sees the shop as part of the CMS site: the shop pages the installer made, the checkout, the policy pages, search and filters, the blocks Commerce brings to the page builder, product feeds for other sites, how visits are counted and which tags of other companies may fire. The pages themselves are edited in the page builder of the CMS; this page lists them, links them and holds the shop's own switches. It replaces the "online store", "preferences" and "sales channels" settings of the shop platforms people know.

## Where it sits
- Menu: "Storefront" in the Commerce group, with "Languages and currencies" (#39) and "Emails" (#54) under it.
- Route: `/admin/dashboard/commerce/storefront`.
- Breadcrumb: "Commerce" (#23), then "Storefront".
- Opens from it: the checkout steps open #48 (Address), #42 (Delivery) and #35 (Payment); "Custom fields" opens #56; "Words that found nothing" opens #25 on the search report; "See it as a report" opens #25 on the funnel; a left-out product opens #30; a tag opens #59 on its plugin; "Open Extend" opens #58; "Open the cookie notice" opens the cookie settings of the CMS site; page edits open the CMS page builder.
- Opens it: the menu, #39, #25 (the searches link), #62 (set-up steps), #28, #68.
- Permission: `admin:dashboard:commerce:storefront`.

## What it holds
1. Store pick (`<storepick/>` of #3) for a master in All stores. The page works on one store.
2. Head line: "The shop of <store> is part of its site: N pages made by Commerce and N blocks for the page builder."
3. Four tiles: Pages of the shop ("N of M", "shown to visitors"), Blocks (count, "N added by plugins"), Languages (count, their names), First page shows in ("0.4 s", "drawn on the server, then live").
4. Card "Pages of the shop", with a language switch (codes when more than three): a table with the columns Page, Address (with the language prefix; `{product}`, `{collection}`, `{number}` are filled from the record), Blocks on it (chips), State ("Shown" or "Not shown"), and two buttons (show or stop showing, change in the page builder). The pages: Shop `/shop`, Product `/shop/{product}`, Collection `/shop/c/{collection}`, Cart `/cart`, Checkout `/checkout`, Order status `/orders/{number}`, Account `/account`, Returns `/returns` (not shown at first). Note: a page that is not shown gives "not found".
5. Card "The checkout": "One page, three steps." Three linked steps: Address ("Guest or signed in"), Delivery ("N zones"), Payment ("N ways to pay"); five switches; a warning when a policy page is not live: "Not linked at the checkout yet: <pages (a draft or missing)>. Finish them under Policy pages."
6. Card "Found by search engines": three switches and three lines: Sitemap (the address), Product addresses (live products times languages), Titles ("From the product, changed on its page").
7. Card "Policy pages": a table with the columns Page, Address, Linked in (Footer, Checkout, Emails), State ("Live" green, "Draft" amber, "Missing" red) and a button: "Start from a text", "Publish" (with a change button for a draft) or "Change it". The four pages: Refunds and returns, Privacy, Terms of sale, Delivery, under `/policies/`. Note: a starter text is a first wording, not legal advice. Slot `commerce:storefront:policies`.
8. Card "Search and filters", button "Change": chips of what the search box looks at (Name, Text of the product, SKU, Tags; the ones off greyed), chips of the filters on a collection page (Price, In stock, the options of the products, then custom fields made filters on #56), the groups of words that mean the same (or "None yet. A buyer who types "cup" finds only products that say "cup"."), the link "Words that found nothing", slot `commerce:storefront:search`.
9. Card "Blocks for the page builder" with a search "Search a block…": one card a block (a small drawing, name, what it does, "On: <pages>", a plugin mark). The blocks of Commerce: Product grid, Featured product, Product page, Collection list, Shop search, Cart drawer, Checkout, Order status, Buyer account. Of plugins, only while the plugin is on: Stars and reviews (Product reviews), Gift note field (Gift notes). Slot `commerce:storefront:blocks`.
10. Card "Product feeds": one card a feed format: name, "Part of Commerce" or the plugin name, pill On or Off, who reads it, a switch; the feed address with "Copy" and "Build it now"; three figures: Last built ("N min ago", "again every hour and after a change"), Products in it ("N of M" products on sale), Left out (count by reason: no photo, no price, no barcode); the left-out products as links; a note when products without a barcode are in a feed that does not need one. Formats: Plain feed link (Commerce; needs photo and price), Shopping search (needs photo, price, barcode), Social shop (photo, price), Price comparison (price, barcode), the last three plugins. A line names the plugin formats that are off, with "Open Extend". Slot `commerce:storefront:feeds`.
11. Card "Visits and tags": "Commerce counts visits itself" ("Always on"; pages seen, where visitors come from, what they search; no cookie of another company), "See it as a report"; the tags of plugins that are on (Analytics tag, Advertising tag), each "After a yes"; or "No plugin with a tag is on in <store>, so no other company sees a visit." with "Open Extend"; a bar of the visitors of 30 days who agreed, said no, did not answer, with a sentence; "Open the cookie notice"; slot `commerce:storefront:tags`.
12. Card "How products look": "Colors and type come from the theme of the site." Two switches: The product card (Plain, Framed, Photo to the edge) and Shape of the photos (Square, Tall, Wide), with up to 5 live products drawn as cards.

## Tabs and filters
- The language switch of card 4 picks the language of the addresses and of the page builder.
- Block search: name and description. Nothing found: "No block fits", "Nothing fits "<text>".", "Show all blocks".
- Export (`<io1/>`, export only): "the shop pages", columns Page, Address, Language, Blocks, State, Title, Description.

## Forms
**Search and filters** (standard form in a drawer; submit "Save"). Sub: "Of the shop of <store>. It counts from the next search of a visitor."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| The search box looks at | multi select | yes | Name, Text of the product, SKU, Tags. "Pick at least one place to look." Default: Name, Text, Tags. |
| Filters on a collection page | multi select | no | Price, In stock and each option of the products. A custom field becomes a filter on #56. Default: Price, In stock, the first option. |
| Words that mean the same | text area, 5 rows | no | Up to 1500. One group a line with = between the words; each line at least two words; a word up to 30 characters; at most 40 lines. |
Save with no change: info toast "Nothing changed in the search and the filters." Otherwise toast "The search looks at N places, a collection page has N filters and N groups of words mean the same." with Undo.

**Switches** (store settings; toast "<title>: on now." or "off now." with Undo):
| Switch | Default | What it does |
| --- | --- | --- |
| Buy without an account | on | The buyer can make one after the order, with one press. |
| Ask for a phone number | per store | Couriers in some countries need it. |
| Let the buyer write a note | on | Shown on the order and the packing slip. |
| Tick box for the terms | per store | With links to the terms and the returns page. |
| Offer the newsletter | on | An unticked box; the newsletter of the CMS. |
| Tell search engines the price and the stock | on | Price, "in stock" and stars in a result. |
| Put products and collections in the sitemap | on | Never a draft or archived product. |
| Make a share picture for each product | off | First photo with name and price. |

## Actions
- Open the page builder; View the shop (the shop address in a new tab).
- Show or stop showing a page: no confirm, toast with Undo. Stopping Cart or Checkout asks "Stop showing <page>?" ("Without this page nobody can buy. Do this only while you rebuild it."), toast "<page> is not shown any more. Nobody can buy until it is back."
- Change a page: opens it in the page builder in the chosen language.
- Start from a text: makes the policy page as a draft in the page builder with a starter text; toast "... Read it, make it yours, then publish it." with Undo.
- Publish: confirm "Publish <page>?" ("Visitors can read it at <address>, and the shop links to it in: footer, checkout and emails."); toast "<page> is live. The shop links to it now."
- A feed switch: off gives "<feed> is off. A site that reads it gets "not found"." (warning); on gives "<feed> is on again, with N products." Copy: toast with the address. Build it now: "<feed> is built again: N products in it, N left out." (an off feed says to switch it on first).
- A block: a drawer with chips (Part of Commerce or the plugin, "On N pages"), "Settings in the page builder" (such as Collection, In a row 2 to 5, Filters, Sort for the grid), "Used on", a note that a block reads live data, and "Add it to a page".
- Card and photo shape: toasts "Product cards look different on every page now." and "Photos are cut to the new shape. The files are not changed."
- All need `admin:dashboard:commerce:storefront`.

## States
- Loading: skeleton tiles and cards.
- Pills: page Shown / Not shown; policy Live / Draft / Missing; feed On / Off.
- Empty: no block fits; no tag plugin; no word groups; no left-out products ("every product fits").
- Store admin: their store only. All stores: the master picks the store; addresses use that store's host.

## Live
- `commerce:<store>:plugins`: a plugin switched on or off adds or removes its blocks, feed formats and tags.
- The other figures are read on load; #3 lists this page under no other topic. Blocks on the shop read live data themselves, so a price or stock change shows without saving a page again.

## Rules
1. The shop pages are CMS pages made by the installer, found by their `extra` record, and never overwritten after the owner edits them.
2. A page that is not shown answers "not found"; without Cart or Checkout nobody can buy.
3. The checkout links only live policy pages.
4. A feed holds the live products that have what its format needs; the others are left out with the reason. Feeds are built again every hour and after a change.
5. A tag of another company fires only after the visitor agreed in the cookie notice of the CMS; the visits Commerce counts need no agreement and leave nothing to another company.
6. Search and filter changes count from the next search.
7. A block of a plugin exists only while the plugin is on in the store.
8. A draft or archived product is never in the sitemap.

## Data
- Reads: the CMS pages with a Commerce `extra` record per language, `Product` (live, photo, price, barcode), `CustomField` (filters), `StoreProfile` (switches, search, card style, photo shape, policy states, feed switches), the site's visits and consent counts, the plugins of mishka_installer, the site languages.
- Writes: `StoreProfile` keys through `Settings.define/3`; CMS pages (shown, a policy draft, publish) through the page builder services.
- Aggregates: the shared numbers `zones`, `ways` and `langs` (#35, #39, #42, #55); one count of live products and of products missing a photo, price or barcode.

## How to build it
- Shape: custom page (#3): the page builder owns the pages; this page lists and links them. Pages, policies and feeds are gervaz tables in card form; the search form is a standard form in a drawer.
- Reads by `assign_async` per card. About six queries: pages, policies, settings, product counts, visits, plugins.
- Feeds are built by an Oban job every hour and after a product change; "Build it now" queues it.
- Installer events: the plugin points on the page are `commerce:storefront:policies` (a policy page of its own; returns `%{id, name, path, links}`), `commerce:storefront:search` (a search of its own; gets `%{site_id, query, filters}`, returns results), `commerce:storefront:blocks` (kit components; returns component descriptors), `commerce:storefront:feeds` (a feed format; returns `%{id, name, needs, render}`), `commerce:storefront:tags` (a tag; fires only after consent). Stage #7 also names `commerce:search:before_query`, run before every shop search.
- Tests: a page shown and hidden, the Cart and Checkout confirm; a policy from none to draft to live and the checkout warning; search form checks (40 lines, 30 characters, two words a line); feeds leave out products with the right reason; plugin blocks and formats vanish when the plugin is off; a tag never fires without consent; no public page is a LiveView of the extension.

## Depends on
- Stage #7; #5 for products; the CMS page builder and UI kit; #20 when a core part is missing.
- Pages: #39, #54, #25, #30, #35, #42, #48, #56, #58, #59, #62, #68.

## Decisions taken in the design
- Commerce makes eight shop pages; Returns starts as not shown.
- Policy pages are CMS pages from a starter text, never published without a person.
- The plain feed link is part of Commerce; every other format is a plugin.
- Commerce counts visits itself with no cookie of another company.
- Colors and type come from the site theme; only the card style and the photo shape are the shop's.
- Open: owner question 3 of #1, whether this page shrinks to a list of links.
- Open: "First page shows in 0.4 s" is a fixed number; measure it or drop the tile.
- Open: the defaults of "Ask for a phone number" and "Tick box for the terms" differ by store in the page; pick one.
- The plugin points of the page are `commerce:storefront:blocks`, `commerce:storefront:search`, `commerce:storefront:feeds`, `commerce:storefront:tags` and `commerce:storefront:policies`, the same names as in stage #7.

## Done when
- [ ] The eight shop pages are listed with their addresses in each language and open in the page builder.
- [ ] Hiding a page gives "not found"; hiding Cart or Checkout asks first.
- [ ] A policy page goes from missing to draft to live, and the checkout links it once live.
- [ ] The search form saves, validates and changes the shop search on the next search.
- [ ] Each feed counts and lists the left-out products with the reason, and its switch takes it offline.
- [ ] A plugin switched off leaves no block, feed or tag of it.
- [ ] A tag fires only for visitors who agreed.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
