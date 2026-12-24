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

## Custom fields and rules

- A rule cannot wait for "an order has a note", since nothing tells it. Hide cash on delivery and a support task are no steps, since nothing is
  behind them. Each is a line in `Moments` or `Steps` when its lane lands (#57).
- The export of the list of fields and of rules, and the import of records of a type, come with the Io lane (8.1).
- `commerce:fields:records`, a plugin that brings a kind of record of its own, is not told yet (#56).
- A custom field is no filter of the list of orders.

## Fulfilment and One parcel

- The pick list is by name: the stock keeps no place on a shelf (#44).
- No hour of the courier on the page: no setting of a store says when one comes (#44).
- "Export" of One parcel comes with the Io lane (8.1) (#45).
- What came back goes on the shelf, or money goes back, with the returns (6.2). Until then a person counts it in on Stock.
- The core of Commerce ships no real courier, so a store without a plugin types each number (#45).

## The menu

- Each lane puts its own pages under the parent of #3's table: Live view and Reports under Overview;
  Returns and Abandoned carts under Orders; Segments under Customers; Tax and Payouts under
  Payments; Stores and Plan and
  usage under Settings.
- Who may open Stock and not Products (the ready set `packer`) has no Stock in the menu with the core of Hex (0.0.10);
  the page opens by its address. The core's next release moves it up (mishka_cms_core #235): then raise the
  requirement in `mix.exs` and take the other branch out of `areas_test.exs`.

## Every page

- With the core of Hex (0.0.10) a busy shop's page reads its numbers once for each burst. The core's next release keeps
  two reads five seconds apart (`every:` of `LivePage.follow/3`, mishka_cms_core #235), which `LiveSwitch.tables/3` asks
  for already: then raise the requirement in `mix.exs`.

## Overview

- "Check and repair" opens the core's modal, which draws with a kit's modal: the button comes with the
  shop's kit (lane 4.3, #7). Until then the same checks are in the CMS's own "check and repair" window.

- No card shows what no row holds yet, and none is drawn empty. Each comes with its lane: the funnel from visit to order and carts
  left (5.1, 6.3), returns (6.2), parcels, labels and the days from paid to sent (6.1), fees, the cost of goods and "what the store
  keeps" (7.1, ADR 0090), the channels of an order, the slowest sellers, marks of what happened on the chart (#23).
- Not on the page: "Import / Export" (8.1), "Ask Automation" (2.1), and a goal for All stores (the goals are in several currencies).
- "Pages seen" and the words buyers search for are of days in UTC, everything else is of the store's own day.
- An export of the numbers and a link that opens the chart as a table come with Reports (7.x, #25).

## Storefront and the shop

- No tag of another company loads until the CMS has a cookie notice that asks (`Storefront.Tags.allowed/3` waits for its answer) (#38).
- The switches of "The checkout" are kept, and nothing obeys them until lane 5.1 (#38). The slot `buy` is empty until then.
- The form that asks for a back in stock email comes with the cart's blocks: lane 5.1. The emails and their pages are there.
- A collection has one address in all languages (#7), and no photo of its own: it borrows one of its products (`Storefront.Groups`).
- The search finds no broken plural of Arabic (فناجين for فنجان) and does not take a typed compound word apart (ADR 0048) (#38).
- A site that changes its main language keeps the name of an option and its values as they were, until somebody renames them (ADR 0049)
  (#38).
- "Visits and tags" has no way to the report of visits until Reports exists (#38). The country of a visit is not counted (ADR 0042).

## Emails

- Listed, switched and worded, and sent by nobody until their lane: "Your return is approved" (6.2), the three of a cart (6.3) and "Your data
  file" (6.4). Each is one call of `Mail.post/3`, and then `later: true` goes from `Mail.Kind.own/0` (#54).
- "Notices for your team" has two of the four of the board. A return and a payout tell nothing yet (6.2, 7.1), and a dispute is no event
  a plugin hears (#54).
- What came back and what was opened are known only through a plugin of the provider: the core's mailer has no event for them (ADR 0051).
- The texts are exported and not brought in: no import runs yet (lane 8.1).
- Who the emails come from is changed by who may change the core's mailer, since it is one setting of the site for every email (#54).

## Import and export

- An import takes a link to a file. Choosing a file on this computer comes with the Io lane, and so does the
  run itself: the form hands over an `IoRequest` and nothing reads it yet.

## Products and One product

- With the orders lane: "Units sold, 30 days", the sales in money, "Best selling first" (#29); "Sales" and "Latest orders
  with it" (#30). Until then the list counts the units sent.
- "Same collection" of the related products (#31): the ways to fill them are hand and best sold.
- The forms of a discount ("abc" as the amount, then percent) and of local delivery ("abc" as the distance, then postcodes) refuse
  the save without a word, for a part that is hidden by then. `CollectionForms.Submit` is the way out; with the next gervaz the
  form at least says it. A shipping rate has the same shape and is not proven.
- `opts` for `CollectionRule.holds/3`, before other plugins exist.
- With the Io lane (8.1): Import, and an export as Excel or JSON that runs in the background.
- Whether a product may go live with no photo at all, drawn as its tile, is the owner's to say. Now it needs one (`Sellable`), and only one
  whose picture was thrown away stands without.
- The editor has no box for a variant's barcode or its low mark (both are kept, and Stock sets the low mark) (#31).
- Draw when their lanes land, in the editor: "Ask Automation" (#31).
- A plugin's kind cannot keep a key on a product: `kind_data` is not sealed, so the save refuses it. Sealing it needs
  `SealSecrets` for the product and for its variants, inside the save of `content:`.
- With their lanes: the payment fee of "Money on one unit", "Ask Automation".
- The phone board (#64) has a live switch and one sheet for price and stock. Here the phone has the page in one column.

## Order flow

- Drawn when their lane lands, and by nothing until then. Automation (7.x): the tile and the list of workflows that start at a step, and the
  line that Automation is off. Import / Export (8.1). Extend: "Open the plugin" of a plugin's step (#28): its page is
  `/admin/dashboard/commerce/extend/<key>`.
- In the place of "Where the steps show" stands "What the buyer follows", until the pages and emails it lists exist (#28).

## Orders

- Drawn when their lane lands, and by nothing until then. Returns (6.2): the tile "Returns to answer", the tab's returned orders, "Back in stock" of a refund, store credit instead of
  money. On the page of an order: "Send the receipt again" and "Tell the buyer", which are `send_letter_again/1` and `Mail.post/3` now. Import / Export (8.1).
  Invoices: a plugin adds them to Documents (`Plugin.OrderDocument`).
- Tax that was told to a tax service is not told again after an order is changed: `pay/tax_registration.ex` has no call for a
  correction. Lane 7.1, before a store collects tax through a service.
- The search of the orders reads every row (about a second with 100,000 orders). A trigram index needs `pg_trgm`, which a host has to allow.
- The tax of an order that is handed over is asked with the store's country alone: a store has no address in parts, and a tax service of
  the United States wants a postcode. It is refused with that reason until Settings holds one.
- New order takes one product; more are added with "Change this order".
- What a payment's order is, and the tax collected (`DayTotal.tax_total` holds it), on the pages of money: lane 7.1.
- What a courier says passes the steps between, a plugin's own too: its `ready/2` is not asked, and no history line and no
  `step_done` tells of a step that was passed. Lane 6.1.
- An order with nothing to send goes Packed and Shipped all the same. Its lines say `delivered: false`, and `Path.goes?/2` is the one place to
  change. The lane of digital goods.
- A cancel is told as `commerce:order:changed`. A notice of its own, `commerce:order:cancelled`: lane 5.3, before the emails.
- The checkout asks `Buyers.blocked?/2` before it opens a payment, since orders do not. Lane 5.1.
- A guest has no way to read their order after paying. It needs a random token, kept as a hash, for the thank-you page and the link in the
  email. Lane 5.1.
- Money given back as store credit is not counted as given back, so such an order is not cancelled. Lane 6.2.
- A discount a person gives by hand on a new order has to be a part of `Offers.Applied`: the window New order has none (#26).

## Payments, One provider and Tax

- With mishka_pay 0.0.4 of Hex there is no way to pay by hand, and a live key pasted among the test keys is not refused:
  that release cannot say which set a key is of. Raise the requirement in `mix.exs` with mishka_pay's next release.
- Drawn when their lane lands, and by nothing until then. Payouts (7.1): "Ready for the bank", "To the bank". Orders (4.4):
  the order of a payment, "Lines to watch", the tax collected, "For the tax office". Import / Export (6.1).
- The random runs of `life_test.exs` do not notice when the refund cap, the driver, the cap of what an order owes or the mark of
  an attempt given back is taken away. Direct tests do (`owed_test.exs`, `driving_test.exs`, `opening_test.exs`).

- With gervaz after 0.0.16: the date fields of a discount say which day is today in the store (`today`, as the store's clock
  has it), so its calendar rings the store's day and not UTC's. Until then it rings the day in UTC. The line is
  `today fn state -> Helpers.TimeZones.today(state.current_user.site_id) end`, tried once in a browser against the gervaz
  branch; `pre_order_ship_by` of a product and the expected day of a delivery take it too.
- A refund mishka_pay calls `Invalid` is read once more before it is believed, since a refund sent again after a lost answer is
  answered so (mishka_pay #84). With that fixed, `Refunding` can believe the answer.

## Settings

- Escape in a window with something typed leaves the keyboard behind the question, and a switch in a table's row loses
  it once pressed: both need the core and gervaz (`docs/handoffs/2026-12-22-settings.md`, "Put right").

- Drawn when their lane lands, and by nothing until then: the switches of orders, stock and buyers, the tiles of
  "Set up elsewhere" but Languages, "Invoice number", "Close the store" (with orders), "Also stop new orders" of a
  pause (the checkout reads `StoreProfile.state`), Import / Export and "All stores" in the header (#55).

## Languages and currencies

- Import / Export of the texts, for a translator, comes with lane 8.1 (#39).
- "Shown to": the share of visitors who read each currency is counted now (`Storefront.VisitDay`) and not drawn yet (#39).
- A language is added, and the main one chosen, in the CMS's own settings: the button leads there (#39).
- "Addresses keep their script", and Emails under "Also in each language", come with the emails (#39).

## Catalogue

- The names and values of options, and what a photo shows, are in one language. The plan has texts a
  language for the product alone.
- Two variants that swap their SKU or their option values in one save are refused by the unique index:
  it takes two saves.
- The plan's cap on products is asked for and always answers yes, until the plans lane gives
  `Limits` its numbers. It has no test until then.

## Stock

- The Stock page has no Import and Export, no "Ask Automation" and no order number in its log until those lanes land.
- The open orders of the samples hold no units and have no sales in the log, so "Held by orders" is 0 and "Lasts about" says "no sales yet" there.
- The number fields outside Stock (discounts, delivery, a store's settings) are still gervaz's `:number`, which refuses "1,250"
  and Arabic digits: move each to `MishkaCommerceWeb.FieldTypes.Whole` with its own lane.
- With gervaz 0.0.16 of Hex the keyboard falls to the page's start after Escape on a page of several windows, and F8 does not
  reach an Undo. Both come with its next release (mishka_gervaz #83): then `@undo_ms` of the Stock page goes too.
- With the same gervaz "Set to" says "Units is required" before anything was typed: a form of a record that is there showed every
  error at its first change. Its next release waits with a field nobody was in yet (mishka_gervaz #83).
- A stock change saved from a row's window leaves the keyboard at the page's start: the news of the change reads the list again
  (`gervaz_refresh`), which draws every row as a new element, and a sale elsewhere does the same to who stands in the list.
  `Table.touch/2` keeps the row, once the news of a level names its variant and the sets it is in. F8 still reaches the Undo.
- `Catalogue.Holds` knows the units held; the open orders come with lane 5.2.

## Customers and One customer

- Drawn when their lane lands, and by nothing until then. Over `Numbers.buyers/3` and the orders (7.1): the tiles "Come back", "Worth over time"
  and "Average order", the columns Orders, Spent and Last order, "Spent most first", the groups, and on One
  customer "What they like". "How a group fills itself" comes with the groups. Import / Export (6.1). Privacy (6.3): "Send them their data" and "Erase this person".
  Email (the mail lane): "Email" and "Email them".
- Store credit has a column of its own until Spent is there to stand under (#48).
- The design says a buyer gets an email when their credit changes. It goes now, and the window does not say it (#49).
- "Ask Automation" is not on One customer: the button of lane 2.1 stands on Overview alone (#49).
- "On this site" shows the account alone. How they sign in, when they last did, their comments and their files
  are the CMS's and other plugins' to tell (#49).
- The samples have no answer about emails, since the design's data has none: "Take emails" starts at nothing.
- The privacy lane (6.3) also clears `facts["tag"]` of a customer's history when it erases them (ADR 0012).
- The Live button belongs in the top bar, as on every board: the core's bar has no place for a page's button yet.
- "Also bought as", "Pays in" of the currency a buyer reads prices in, and an order's line in the history: orders (4.1).
- The customers' lines in the CMS's Activity log show when the log is opened, and do not come live.

## Discounts, One discount and Segments

- Drawn when their lane lands, and by nothing until then. Orders (4.4): "Orders that used it", the share of all orders and
  sales, the store's average order, the conditions on orders, money spent, days and group, their ideas, and "How all buyers split".
  Email (the mail lane): "Put it in an email" and "Email them". Automation: "Ask Automation" and "Use it in a workflow".
  Import / Export (6.1).
- "Try it on a cart" counts with an example delivery of 7.00. `MishkaCommerce.Delivery.offers/2` has the store's real prices now:
  the lane that next opens One discount asks it.
- `?code=` in the shop's address is read by nobody (#26).
- The page tests of products, stock, customers, languages and settings wait by a number of renders: `ConnCase.at_rest/1` is there for them.

## Shipping and One shipping zone

- Drawn when their lane lands, and by nothing until then. The page Shipping (#43), whose parcels are there now: the parcels of 30 days, what buyers paid beside what
  the postage cost, the days promised and real, "Latest parcels", the card "A parcel to", the cost of a label in "Try a cart", the
  card about customs, "Insure parcels".
  Import / Export (8.1). How many visitors come from a country with no zone: Reports (7.x).
- "Picked %" of a rate, the share of buyers who took it, needs orders: Reports (7.x) counts `delivery.key` of the snapshots. The line
  "Courier" of the card "This zone" needs a courier of a zone, and a rate has none (ADR 0030): lane 6.1, once a label is bought for it.
- No plugin that measures a distance ships with Commerce, so local delivery by a distance waits for one
  (`MishkaCommerce.Plugin.Distance`).
- `parcels` and `way: :back` of `Delivery.Request` are for a caller that splits an order or takes it back: 6.1 and the returns.
- Nothing calls `MishkaCommerce.Delivery.choose/3` until the checkout (5.1), which hands `seen:` to it, `off:` to
  `Answer.to_snapshot/2` for a free delivery of a discount, and `:delivery` to `Pay.Tax.calculate/3`. `Delivery.promise/1` is for the product page and the cart
  of the shop, and `Delivery.ready/1` for the checks of the Overview.

## Extend, One plugin and Developers

- Drawn when their lane lands, and by nothing until then. Reports (7.x): a plugin's report, the
  part of "Done when" in #15 that has no page yet. The API (8.4): its address, the base, the limits and "Try it"; a key opens nothing
  until then. Automation (7.x): its triggers and steps. Import / Export (8.1): the button of Deliveries.
- The events `order.refunded` and the rest are told as their notices are; one that no code tells yet is listed as "Not yet"
  (`MishkaCommerce.Extend.Outward`). The lane that tells it gives it its notice there and its body in `Extend.Body`.
- A plugin is installed, updated and removed in `mix.exs`. The design's library, its one-press install and "Updates waiting" need a
  registry of packages, which mishka_installer has not.
- A part of a plugin that raises while it is drawn takes the page with it: a function component runs inside the render of the page,
  and the core's page parts have no fence around it. Commerce guards what it asks before (`shown?`, the component a list answers).

## Cart and checkout

- Store credit is not offered at the checkout, though `Pay.checkout/2` takes it: a buyer has no page yet that says how much they have (6.4).
- The tax number of a company is not asked: `Pay.Tax.calculate/3` takes none.
- The preview of the page builder shows the blocks of the cart empty, with no sample.
- A buyer who starts at a bank's app and comes back in another browser sees no order there, only that the email has it (ADR 0072).
