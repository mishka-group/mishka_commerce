Page: One discount: its rules, its use and what it cost
---
Part of #12, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner opens one discount to see if it pays back and to change it. The page tries the discount on three real carts of the store, so the owner sees what the buyer sees at the checkout before a code goes out. It shows the use day by day, the orders that used it, and hands the code out as a link, in an email, in a workflow, or as many single codes.

## Where it sits
- Menu: lights "Discounts" (#51); it is not a menu link.
- Route: `/admin/dashboard/commerce/discounts/:id`.
- Breadcrumb: "Commerce" (#23), "Discounts" (#51), then the code or "Automatic".
- Opens it: a row or a bar of #51, a "Used in" chip of Segments (#50), the phone (#67).
- Opens from it: an order row opens One order (#27); the segment line opens Segments (#50) on that segment; "Put it in an email" points to Emails (#54); the toast after Duplicate opens the copy (#52).
- Permission: `admin:dashboard:commerce:discount`.

## What it holds
1. Head: the name, a sub line (what it gives, its rules, when it runs), the state pill, the code chip ("Automatic, no code" when it has none), the store chip in All stores.
2. Four stat tiles: Used ("N" or "N of limit", with the percent of the store's orders in 30 days); Sales with it; Given away ("×N.N back in sales"); Average order with it (green when above the store's average, which is shown under it).
3. Card "Try it on a cart" with a switch: Small cart, Usual cart (default), Big cart. The three carts are real orders of the store: the smallest, the middle and the biggest. Left: the lines (product, variant, quantity × price, total) and a note on who the cart is tried as. Right: the checkout box with the code (or "no code needed") and an Apply button, a message, then Items, the discount line, the delivery line ("Free" when free), and Total with the old total struck through when it saves.
   Messages: "This code is paused right now.", "This code starts on <day>.", "This code has ended.", "This code is not started yet.", "This code was used up.", "Add X more to use this.", "You save X.", "Delivery is free for this cart.", "Free delivery saves more than this code here, so the code is left out.", "... Free delivery does not count together with this code."
4. Card "Used, day by day": 30 bars of uses, the best day in a stronger colour and in a pill ("Best day: <date>, N times"), a tooltip per day, a tip ("Orders with it are N% bigger than the usual order..." or smaller, or how to start).
5. Card "Orders that used it": the 6 newest. Columns: number and age, buyer and items, total, what came off ("- X" or "free delivery"), payment pill.
6. Side, "The rules": Gives, How, Cart from, Who, How often, Together with, Runs. A segment line ("Only for: <name>. Other buyers read \"This code is not for this account.\"", or red when the segment is gone) with "Open the segment". A limit bar "N of M uses" that turns red when full.
7. Side, "Hand it out" (only with a code): the link `https://<store host>/?code=<CODE>` with Copy; "Put it in an email"; "Use it in a workflow". Below, "Many codes at once": what exists, the first three single codes and "and N more", and the buttons Make many codes (or Make more), Export the codes, Delete them.
8. Side, "What happened": created, started, scheduled, ended, paused, with who; "Every change is also in Activity of the CMS, with who did it."
9. Plugin point `commerce:discount:side`: a card of its own, such as the gift a discount adds.
10. Side, "Remove it": "Orders that used it keep their price." and "Delete this discount".

## Tabs and filters
Only the cart switch (Small, Usual, Big). The orders list shows the 6 newest; the rest are found on #26 by the code.

## Forms
**Edit <code>** (drawer, gervaz standard form; submit "Save"). Sub: "Changes count for the next cart. Orders that used it keep their price." The kind and the code do not change here.
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Name, for your team | text, 60 | yes | |
| Percent / Amount | number | yes, not for free delivery | Percent: whole, 1 to 100. Amount: 1 to the cap of the currency, decimals by the currency. |
| Cart from, 0 for any cart | number | no | 0 to 9,999,999. |
| Who can use it | select | no | Every buyer, or a segment of this store or of every store. |
| Uses in all, 0 for no limit | number | no | 0 to 100,000, and not below the uses so far: "It was used N times already." |
| Only on a first order | toggle | no | "A buyer who ordered before does not get it." |
| Once for each buyer | toggle | no | "Counted by the email of the buyer." |
| Can be used together with | segmented | yes | Nothing else, Delivery discounts, Any other discount. |
| Starts | date | yes | Filled from the discount. Year, month, day (such as 2026-12-20); a gervaz date field in the build. Help: "Year, month, day. A day after today makes it wait until then." (for a draft: "Kept for when you start it."). A day within ten years of today. |
| Ends, empty for no end | date | no | Filled from the discount, empty when it has no end. Help: "It ends at midnight after this day. A day that passed ends it now." Not before Starts: "The end cannot be before the start (<day>)." |
Save works out the state again from the days: a draft stays a draft; an end that passed makes it Ended; a start after today makes it Scheduled; otherwise a paused one stays Paused and the rest is Active. Toast: "Saved. The next cart gets the new rules.", or when the state moved "Saved. It waits until <day>.", "Saved. Its end has passed, so it has ended." or "Saved. It works at the checkout now." With Undo.

**Make many codes / Make more codes** (drawer; submit "Make the codes", busy "Making…"). Sub: single codes for this discount; each works for one order, follows every rule, and counts as this one discount.
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Prefix | text, 10, first batch only | yes | 2 to 10 letters and digits, no spaces, upper case; not a prefix of another discount. Each code is the prefix, a dash and six letters and digits nobody can guess. |
| (made already) | info, later batches | | "N codes that start with PREFIX- are made already." |
| How many | number | yes | Whole, 1 up to 5,000 less what exists; default 100. |
| (note) | info | | They export as one file with a column for who got each code. |
Toast: "N codes made, PREFIX-XXXXXX and so on. One use each; the file is ready to export." with Undo.

## Actions
- Plugin point `commerce:discount:actions`: a button of its own.
- Import / Export of this discount (#3): Code, Name, Rules, Used together with, Single codes, Uses by day, Orders, Sales, Given away.
- Ask Automation (#3, #22): "Write the words for the banner and the email" (drafts in Emails and the banner block, in every language of the store) and "Suggest who should get it" (a suggestion on the discount).
- Duplicate: a copy saved as a draft, name "<name>, copy", code with the next free number at its end. Toast with "Open the copy".
- Pause / Resume / Start now: by state, no confirm, toast with Undo. Start now (draft or scheduled) starts it today and keeps its end date.
- Edit: the form.
- Copy the link: "The link is copied."
- Put it in an email: a toast that points to Emails (#54), where a template takes the code with one press.
- Use it in a workflow: opens Mishka Automation with the step "Give a discount code" set to this code (#22).
- Make many codes: refused at 5,000 ("... Duplicate it for more."). Export the codes: `<prefix>-codes-<store>.csv`. Delete them: danger confirm "Delete the N single codes?"; the codes stop working, orders keep their price, the main code stays.
- Delete this discount: refused while it runs ("Pause it first. A discount that works at the checkout cannot be deleted in one press."). Otherwise a confirm; toast with Undo.
- Permission: `...:discount` for all.

## States
- Loading: skeleton tiles and cards; the chart and orders load on their own.
- Not found: "This discount is gone. It was deleted, or it belongs to a store you are not looking at." with "Back to Discounts".
- Not used: "Not used" pill, "Nothing to draw yet.", "No order used it yet."
- Store admin: one store. All stores: the store chip; money in the discount's own currency.

## Live
- `commerce:<store>:orders`: an order with this discount moves the tiles, the chart's today bar, the limit bar and the orders list.
- A start, an end or a full limit moves the state pill and the cart message.

## Rules
1. Edits count from the next cart; an order keeps the price it was placed at.
2. The limit can never be set below the uses so far. An end is never before the start; saving the days sets the state again (end passed: Ended; start ahead: Scheduled; a draft stays a draft).
3. A running discount cannot be deleted; pause it first.
4. A deleted discount stays named on the orders that used it.
5. Single codes: at most 5,000 per discount, one order each, every rule of the discount applies, unique prefix per store.
6. "Nothing else": when free delivery also applies, the buyer gets the one that saves more, not both.
7. A percent off is the percent of the items; money off never exceeds the items; free delivery makes delivery zero.
8. The cart preview uses the same function as the checkout (`commerce:discount:before_apply` included), so what the page says is what the buyer sees.

## Data
Reads: `Discount`, `DiscountUse` (per day, 30 days), `Order` and `OrderLine` (the three carts, the 6 newest uses), `Segment`, `ShippingRate` (delivery in the preview), Activity of the discount.
Writes: `Discount` (edit, state, duplicate, batch, delete), the single codes.
Aggregates: uses, sales with it, given away, average order with it, uses per day; one grouped read.

## How to build it
- Custom detail template of Commerce made of gervaz parts; the edit form is a gervaz standard form with choice cards and a relation picker for the segment; the use chart is a Commerce component at the side.
- The discount with its aggregates in one read; the chart, the carts and the orders each in `assign_async`.
- The preview calls the checkout's discount function on a built cart; it writes nothing.
- Make many codes: an Oban job when the number is large; the file through the export of #3; the admin is told by `MishkaCmsCore.Notify.deliver/2`.
- Plugin points: `commerce:discount:actions`, `commerce:discount:side`, and the checkout's `commerce:discount:before_apply`.
- Automation: a step type "Give a discount code" on `automation:step_types` (gives a one-time code of this discount); Ask Automation jobs for the two tasks above (#22).
- Tests: every message of the preview, the three carts, "nothing else" against free delivery, limit not below uses, delete refused while active, duplicate code numbering, batch limits and unique prefix, single code works once, edit counts only for new carts, edited days move the state (Scheduled, Ended) with Undo, Start now keeps the end, not found, permissions, tenant isolation.

## Depends on
- #12; #8 (checkout); #9 (orders); #10 (delivery prices).
- Pages: #51, #50, #27, #54, #26.
- #22 (step "Give a discount code", Ask Automation), #19 (export of rows).

## Decisions taken in the design
- The page leads with a live try on three real carts of the store.
- Kind and code cannot be changed after creation; Duplicate makes a new one.
- Single codes belong to one discount and count as it; a cap of 5,000.
- Delete needs a pause first.
- A code is handed out as a link that fills it in.
- The edit form has no choice cards: the kind of a discount is fixed once it is made.
- Open: the shared names have no resource for the single codes; they need one (code, used by, order) next to `DiscountUse`.
- Starts and Ends are changed in the edit form; the state follows the days, so no separate "reschedule" action exists.

## Done when
- [ ] The preview shows the same result as the checkout for small, usual and big carts.
- [ ] Edit refuses a limit below the uses and changes only new carts.
- [ ] Editing Starts to a day ahead makes it Scheduled, an Ends that passed makes it Ended, and the toast says so; Undo restores it.
- [ ] Pause, Resume and Start now work with Undo; Delete is refused while running.
- [ ] 500 single codes are made, exported, and each works once.
- [ ] Duplicate gives a draft with the next free code.
- [ ] The day chart and tiles match the `DiscountUse` rows.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
