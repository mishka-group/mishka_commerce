# What is still a placeholder or a known gap

The admin pages follow the design (`develop/mishka_commerce_design/site`) and their issues (#23 to #69).
Where Commerce does not store the data yet, a page shows a placeholder value. Every placeholder has a
`# TODO:` in the code, and a line here. Delete the line when the page reads real data, with the
placeholder and its `# TODO:`, in the same commit.

A known gap (something a page cannot do yet, written in a doc, a guide or a code comment) has a line here
with its GitHub issue, under its page. Delete the line and every mention of the gap in the same commit
that fixes it. Done work is never kept here as a ticked line. Planned work is not a gap: it lives in the
issues.

Find the placeholders in code with:

```bash
grep -rn "# TODO" lib
```

## Overview

- "Check and repair" opens the core's modal, which draws with a kit's modal: the button comes with the
  shop's kit (lane 4.3, #7). Until then the same checks are in the CMS's own "check and repair" window.

- Against the design, for lane 5.4: the subtitle "All of {store} on one page..."; the header's "Store details"
  button; the "Needs you" line and its "all clear" pill; the empty state in the middle with its 36 px tick; the
  "Settings" button is 32 px high on a phone and should be 44.

## Emails

- The row that is open beside the list has no lilac ground: a table template is not told what the page has
  open (#3).

## Import and export

- An import takes a link to a file. Choosing a file on this computer comes with the Io lane, and so does the
  run itself: the form hands over an `IoRequest` and nothing reads it yet.

## Products and One product

- With the orders lane: "Units sold, 30 days", the sales in money, "Best selling first" (#29); "Sales" and "Latest orders
  with it" (#30). Until then the list counts the units sent.
- With Collections (lane 3.3): their filter, tile, bulk action and chips, and "same collection" of the related ones.
- With the Io lane (8.1): Import, and an export as Excel or JSON that runs in the background.
- With the product editor (lane 3.2): "Add product", "Edit" and "Translate" draw once its routes are there
  (`MishkaCommerceWeb.Shared.Pages`), and so does "Open in Stock" with lane 3.4.
- With the storefront: "View on the site" and the whole address. Now the card shows the last part of it.
- With their lanes: the custom fields' card, the payment fee of "Money on one unit", "Ask Automation".
- The phone board (#64) has a live switch and one sheet for price and stock. Here the phone has the page in one column.

## Settings

- The card's picture is the shop icon for every store. The design has a mark of the store's own, which no
  store has yet.

- Drawn when their lane lands, and by nothing until then: the switches of orders, stock and buyers, the tiles of
  "Set up elsewhere" but Languages, "Invoice number", "Close the store" (with orders), "Also stop new orders" of a
  pause (the checkout reads `StoreProfile.state`), Import / Export and "All stores" in the header (#55).

## Languages and currencies

- A row of "Texts that are missing" opens One product; with lane 3.2 it opens the editor with that language on: `path` in
  `Catalogue.Hooks.ProductTexts`.
- "Shown to": the share of visitors who read each currency needs the counts of the storefront lane (#39).
- A language is added, and the main one chosen, in the CMS's own settings: the button leads there (#39).
- "Addresses keep their script" and "Also in each language" (emails, papers) come with the shop's pages and the
  emails (#39).

## Catalogue

- The names and values of options, and what a photo shows, are in one language. The plan has texts a
  language for the product alone.
- Two variants that swap their SKU or their option values in one save are refused by the unique index:
  it takes two saves.
- The plan's cap on products is asked for and always answers yes, until the plans lane gives
  `Limits` its numbers. It has no test until then.
- "Low" and "Sold out", the list's stock filters, wait for the stock levels of lane 3.4. What they
  compare with is here: `Variant.low_from`, `Product.count_stock` and `sold_out_way`.
- `Catalogue.Holds` has no holder yet: lane 3.4 adds the units held, lane 5.2 the open orders. Until
  then nothing but a set keeps a product from being deleted.
