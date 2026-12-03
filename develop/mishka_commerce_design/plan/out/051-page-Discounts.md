Page: Discounts: codes and automatic offers
---
Part of #12, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner makes and watches every discount of the store: a code a buyer types at the checkout, or an automatic offer every cart that fits gets by itself. For each one the page says what it brought in sales and what it gave away in the last 30 days, so a discount that does not pay back is easy to spot. It also sets what happens when two discounts meet at the checkout.

## Where it sits
- Menu: entry "Discounts" of the Commerce group (no count).
- Route: `/admin/dashboard/commerce/discounts`. Tab, search, "how" and "gives" are kept in the URL.
- Breadcrumb: "Commerce" (#23), then "Discounts".
- Opens it: "Make a discount for them" on Segments (#50); the phone (#67). The Overview card "Discount codes" (#23) shows the same 30-day sums.
- Opens from it: a row or a bar of the first card opens One discount (#52); a segment line opens Segments (#50) on that segment; the toast after "Create" opens the new discount (#52); a gift card buyer opens One customer (#49); "See it in Extend" opens the Gift cards plugin on #59.
- Permission: `admin:dashboard:commerce:discount`.

## What it holds
1. Head line: "N discounts work at the checkout right now. A code is typed by the buyer, an automatic one counts by itself." In All stores it starts "All 3 stores, money in USD." (counted).
2. Four stat tiles: Work right now (count of active, with "N paused, N scheduled" or "none paused or scheduled"); Orders with a discount (percent of the orders of 30 days, "N of M in 30 days"); Sales with a discount (amount and percent of all sales); Given away (amount and percent of all sales, one decimal).
3. Card "What each one brought, and what it cost": the six discounts with the most sales in 30 days. Each row: code (or "Automatic") and what it gives, a long bar of sales with it and a short bar of what was given away (both scaled to the biggest), the sales and "X given, ×N.N". A pill "For each 1 given away, N came in as sales". A tip names the one that pays back best. Empty: "No discount was used in the last 30 days."
4. One card with saved views, tabs, a toolbar and the table:
   - Toolbar: search, "How a buyer gets it" select, "What it gives" select, and "N discounts" on the right.
   - Columns: Discount (icon by kind, name, code or "Automatic, no code", "+ N single codes" when it has a batch), Gives (what it gives, the rules line such as "from $40 · first order only · once for each buyer · 500 uses in all", and "Only for: <segment>" when it has one, red "Its segment is gone: nobody can use it" when that segment was deleted), Store (All stores only), Used ("N of limit" with a bar that turns red when full, or "N times"; then when it runs), Sales with it, Given away (with "×N back"), State pill, and the row buttons.
   - Ended and draft rows are faded. Ten rows, then "Showing N of M." and "Show more" (10 more).
   - Footer: the numbers are of the last 30 days; "Given away" is what buyers did not pay because of the discount; "×" is sales for each 1 given away.
5. Gift cards card, only where the plugin Gift cards is on (plugin point `commerce:discounts:kinds`): columns Card (code, "Bought by <name>" or "Issued by your team"), For (email, line, age), Store, Worth, Left to spend (with a bar), State, and Switch off or on. "Issue a gift card" button. This card belongs to the plugin.
6. Card "When two discounts meet": One code for each order (the buyer picks); An automatic discount and a code (both count, the automatic one first); Two automatic discounts (the one that saves the buyer more); Never below zero (a discount stops at the price of the items); Tax (counted after the discount). Switch "A code counts on top of free delivery" (on by default). A line counts the discounts by "used together with": nothing else, delivery discounts, any other discount.
7. Card "Where a code can come from": emails and the newsletter, Mishka Automation, a tag on the buyer. Without the Gift cards plugin: "Gift cards are a plugin that waits in the library." with "See it in Extend". Plugin point `commerce:discounts:kinds`: a kind of its own, such as buy two get one, points or a gift card.

## Tabs and filters
- Tabs with counts: All, Running, Paused, Scheduled, Ended, Drafts.
- Search "Search a code or a name…": name, code, prefix of the single codes.
- How a buyer gets it: Code or automatic (default), With a code, Automatic, With many single codes.
- What it gives: Gives anything (default), Percent off, Money off, Free delivery.
- Saved views (#3): "Every discount" and three ready ones: "Codes that run now", "Automatic, running", "With many single codes".
- Nothing found: "No discount here", with a search "Nothing fits \"text\".", else "This tab is empty."; button "Show all" clears every filter.

## Forms
**New discount** (drawer, gervaz standard form with choice cards; submit "Create"). Sub: in one store "For <store>.", in All stores "A discount belongs to one store."; "You can change everything later, also while it runs."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Store | select, All stores only | yes | "The code works at the checkout of this store only." Amounts follow its currency. |
| Name, for your team | text, 60 | yes | Such as "10% off for newsletter readers". |
| How a buyer gets it | choice cards | yes | With a code (default): the buyer types it; By itself: every cart that fits gets it. |
| Code | text, 20 | yes, with a code | Upper case, 3 to 20 letters and digits, no spaces; unique: "This code exists already." |
| What it gives | select | yes | Percent off (default), Money off, Free delivery. |
| Percent | number | yes, percent | Whole, 1 to 100; default 10. |
| Amount | number, store currency | yes, money off | From 1 to the per-currency cap (`DISC_MAX`); decimals by the currency. |
| Cart from, 0 for any cart | number | no | 0 to 9,999,999 in the store currency. |
| Who can use it | select | no | Every buyer (default), or a segment of this store or of every store: "Only for: <name>". |
| Uses in all, 0 for no limit | number | no | 0 to 100,000. |
| Only on a first order | toggle, off | no | "A buyer who ordered before does not get it." |
| Once for each buyer | toggle, on | no | "Counted by the email of the buyer." |
| Can be used together with | segmented | yes | Nothing else (default), Delivery discounts, Any other discount, each with its line of help. |
| Start | select | yes | Now (default), On a day you pick, Keep it as a draft. |
| Starts | date | yes, for a picked day | Shown only for "On a day you pick". Year, month, day (such as 2026-12-20); a gervaz date field in the build. Help: "It starts at midnight in the time zone of the store." Must be after today: "Pick a day after today, or start it now." A day within ten years of today. |
| Ends, empty for no end | date | no | Empty means no end. Help: "It ends at midnight after this day." Not before the start (today for Now): "The end cannot be before the start (<day>)." A wrong day: "A day such as <day>: year, month, day." |
Save writes the `Discount` as Active, Scheduled or Draft, with its start day and its end day or no end. Toast: "<code> works at the checkout now." / "... starts on <day>." / "... is saved as a draft." with "Open it".

**Issue a gift card** (drawer of the Gift cards plugin): Store (stores where the plugin is on), Worth (the plugin's smallest card to the per-currency cap), For, their email (120, email check), A line on the card (120), Email the card now (toggle, on). Toast with Undo.

## Actions
- Import / Export (#3): Code, Name, Gives, Cart from, First order only, Once for each buyer, Uses, Limit, Starts, Ends, State, Used together with, Single codes (and Gift card, Gift card balance when the plugin is on); import matches by Code or Id.
- New discount: the form. Press a row: opens #52.
- Copy the code (only with a code): "<code> is copied."
- Pause (Active), Resume (Paused), Start now (Draft or Scheduled); an ended discount has no button. No confirm; toast "<code> is paused. The checkout says the code is not valid right now." or "... works at the checkout now." with Undo.
- Switch "A code counts on top of free delivery": a store setting, toast without confirm.
- Gift card Switch off / Switch on: toast with Undo; the balance stays.
- Permissions: `...:discount` for all; gift card actions follow the plugin.

## States
- Loading: skeleton rows on a tab or filter change; the first card loads on its own.
- Empty store: the shared empty state with "New discount".
- State pills: Active (green), Paused (amber), Scheduled (blue), Ended (grey), Draft (grey).
- Store admin: one store, money in its currency.
- All stores: Store column, the Store field first in the form, money in USD at today's rate.

## Live
- `commerce:<store>:orders`: an order with a discount moves Used, Sales with it, Given away, the tiles and the first card.
- A scheduled discount that starts or an active one that ends or reaches its limit moves tab, pill and counts.

## Rules
1. A code is 3 to 20 letters and digits, upper case, unique in the store.
2. A percent is a whole number from 1 to 100; a money-off amount is at least 1 and at most the cap of the currency.
3. One code per order; an automatic discount and a code both count, the automatic one first; of two automatic ones the bigger saving wins.
4. A discount never takes a line below zero; tax is counted after the discount.
5. "Nothing else" means no other discount counts with it in the cart; two codes count together only when both say "Any other discount".
6. With the switch off, a cart that gets free delivery takes no code.
7. A picked start day is after today; an end may be empty for no end and is never before the start. A scheduled discount starts at midnight of its day in the store time zone and ends at midnight after its end day.
8. A discount for a segment works only for buyers who fit it that day; a deleted segment makes the discount usable by nobody.
9. "Once for each buyer" is counted by email; "Only on a first order" refuses a buyer who ordered before.
10. "Given away" is the money a buyer did not pay; free delivery counts the delivery price.

## Data
Reads: `Discount` (code, kind, value, cart from, limit, first, once, together, segment, start, end, state, batch), `DiscountUse` (order, amount off, day), `Order` (30 days, for shares), `Segment` (name).
Writes: `Discount` (create, state), `StoreProfile` (the "code on top of free delivery" switch through `Settings.define/3`).
Aggregates: per discount uses, sales with it and given away over 30 days; the tiles and tab counts in one grouped read over `DiscountUse`.

## How to build it
- mishka_gervaz table on `Discount`: tabs with counts, filters as read arguments, `:load_more` of 10, `url_sync`, row actions. The first card and the tiles are custom template parts above the table ("head cards above a table", #19).
- One read for the rows with their aggregates; one async grouped read for tiles, tabs and the first card. Two queries a load.
- New discount: gervaz form with choice cards in a drawer. It is one form whose fields follow the kind (`when` fields), not a wizard.
- Start and end are an AshOban job that moves Scheduled to Active and Active to Ended.
- Plugin points: `commerce:discounts:kinds` (a plugin adds a kind: its label, its form fields, how it applies) and `commerce:discount:before_apply` at the checkout (a plugin may refuse or change the amount).
- Tests: every field limit, start day after today, end empty or not before the start, unique code, the meet rules (code plus automatic, two automatic, code plus free delivery with the switch on and off, "nothing else"), never below zero, segment only, first order, once per email, limit reached, tabs and filters together, state changes with Undo, All stores column, tenant isolation.

## Depends on
- #12; #8 (checkout applies discounts); #9 (orders); #10 (free delivery and delivery prices).
- Pages: #52, #50, #49, #23, #59.
- #19 (head cards, saved views, export).

## Decisions taken in the design
- Three kinds only: percent off, money off, free delivery; more come from plugins.
- The page leads with what each discount brought against what it cost.
- "Used together with" has three choices; the default is "Nothing else".
- A code on top of free delivery is one store switch, on by default.
- Gift cards are a plugin, drawn in the plugin point of this page.
- Start is Now, a day you pick (then Starts is required and after today) or a draft; Ends may be empty for no end. Days are typed year-month-day in the page and are a gervaz date field in the build.
- Open: the state pill says "Active" while its tab says "Running"; pick one word (#3 asks one set of words per record).

## Done when
- [ ] Tiles, tabs and the first card agree with the rows.
- [ ] New discount validates every field and lands in the right tab; a picked day makes it Scheduled, an empty end shows "no end".
- [ ] Pause, Resume and Start now change the checkout at once, with Undo.
- [ ] The meet rules hold at the checkout, including the free delivery switch.
- [ ] A discount for a segment works only for its buyers.
- [ ] A master picks the store first and sees the Store column.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
