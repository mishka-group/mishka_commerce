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

## Settings

- The card's picture is the shop icon for every store. The design has a mark of the store's own, which no
  store has yet.

- Drawn when their lane lands, and by nothing until then: the switches of orders, stock and buyers, the tiles of
  "Set up elsewhere" but Languages, "Invoice number", "Close the store" (with orders), "Also stop new orders" of a
  pause (the checkout reads `StoreProfile.state`), Import / Export and "All stores" in the header (#55).

## Languages and currencies

- A row of "Texts that are missing" leads nowhere until One product has its page (lane 3.2): `path` in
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

## Stock

- The Stock page (#34) comes in the next landing of lane 3.4: its table, forms, log and places.
- The two emails of a back in stock request are notices nobody listens to until lane 5.3, and the pages of their links
  (`/commerce/back-in-stock/confirm/:key`, `/commerce/emails/stop/:key`) come with the block of the shop (lane 4.2).
  Until then an asked address waits for nothing and is deleted after 7 days.
- `Catalogue.Holds` knows the units held; the open orders come with lane 5.2.

## Customers and One customer

- Drawn when their lane lands, and by nothing until then. Orders (4.1): the tiles "Come back", "Worth over time"
  and "Average order", the columns Orders, Spent and Last order, "Spent most first", the groups, and on One
  customer the orders, its four tiles, "What they like" and "New order". "How a group fills itself" comes with the groups. Import / Export (6.1). Privacy (6.3): "Send them their data" and "Erase this person".
  Email (the mail lane): "Email" and "Email them".
- Store credit has a column of its own until Spent is there to stand under (#48).
- The design says a buyer gets an email when their credit changes. None goes yet, and the window does not say it (#49).
- "Ask Automation" is not on One customer: the button of lane 2.1 stands on Overview alone (#49).
- "On this site" shows the account alone. How they sign in, when they last did, their comments and their files
  are the CMS's and other plugins' to tell (#49).
- The samples have no answer about emails, since the design's data has none: "Take emails" starts at nothing.
- The customers' lines in the CMS's Activity log show when the log is opened, and do not come live.

## Discounts, One discount and Segments

- Drawn when their lane lands, and by nothing until then. Orders (4.4): "Orders that used it", the share of all orders and
  sales, the store's average order, the conditions on orders, money spent, days and group, their ideas, and "How all buyers split".
  Email (the mail lane): "Put it in an email" and "Email them". Automation: "Ask Automation" and "Use it in a workflow".
  Import / Export (6.1).
- "Try it on a cart" counts with an example delivery of 7.00 until the delivery lane has prices.
- `?code=` in the shop's address is read by nobody until the cart's pages (5.1).
- A discount for some products or collections works (`product_ids`, `collection_ids`) and has no field in the form.
