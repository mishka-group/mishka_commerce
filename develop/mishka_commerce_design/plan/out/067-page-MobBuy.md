Page: On a phone: buyers and offers: one customer, segments, discounts, one code
---
Part of #17, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner with the phone in the hand, at the counter, at a market stall or on the way. They open one buyer and do the next thing for them (answer a return, remind about a cart, send a code), call or email them, look at a segment, pause or start a discount with one switch, make a new code in one sheet, and show a code large or as a QR. It is One customer (#49), Segments (#50), Discounts (#51) and One discount (#52) on a narrow screen. Rules and data of those pages hold here; this issue says only what the phone changes.

## Where it sits
- Menu: One customer and Segments sit under the bottom bar tab "Customers" (Segments is a chip under it). Discounts is the first entry of the "More" sheet. The phone frame is #64.
- Route: the same routes as the big pages (`/admin/dashboard/commerce/customers/:id`, `.../segments`, `.../discounts`, `.../discounts/:id`) at a narrow width.
- Breadcrumb: none. The header has a back button ("Back to the segment <name>", "Back to the segments", "Back to the discounts", "Back to the buyer", "Back to the sheet") or the store tile, the title and the bell. A chip "All customers" goes to Customers on #64.
- Opens from: Customers on the phone (#64) opens a buyer. From here: a return opens One return on #65, a cart opens One cart on #65, an order opens One order on #64, a product a buyer bought most opens One product on #66.
- Permission: `admin:dashboard:commerce:customer` for buyers and segments, `admin:dashboard:commerce:discount` for discounts, `admin:dashboard:commerce:erase` for "Erase this person".

## What it holds
Screen by screen. Each screen has one wide action at the thumb with a line under it.
1. **One customer.** Avatar, name, local name, city and country (store and city in All stores), a menu button. Chips: Overview, Notes, About.
   - Overview: three numbers (Spent with the amount an order; Orders in all; Last order with "every N days", "one so far", "signed up only" or "quiet for 45 days" for a buyer at risk). The group pill (Best buyer, Returning, New, At risk, No order yet), the segments the buyer is in (a press opens the segment), marks (Blocked, Erased, Merged into <name>, Credit <money>, No tax, No newsletter, up to 2 tags). Up to 2 alerts: a return asked for or on its way back ("Answer" or "Open"), a cart left ("Remind" or "Open"). Plugin point `commerce:mobile:customer` (loyalty points, a subscription). "Last orders": up to 4 (number, age, total, first item "and N more", fulfilment or payment pill).
   - Notes: the note of the team (a press opens the note sheet), the tags (the last 2, a press removes one), "A new tag" and "Add tag", switches Newsletter ("Said yes" or "Orders only") and Tax-exempt ("No tax charged" or "Pays tax"), Store credit with its balance and three add buttons and Clear.
   - About: Email, Address, Language, Signs in with, Here since. The review line when the plugin Product reviews is on. "Bought most": up to 3 products with "N pieces".
   - Thumb: a Call and an Email button beside one wide button that fits the buyer (see Actions).
2. **Note sheet.** "What the team should know", up to 300 letters with a counter, "Said often": Call before delivery, Prefers the post office, Gift wrap, always, Buys for a cafe.
3. **Customer menu** (a sheet): Add or change the note, Ask Mishka Automation (when on), Merge a double buyer, Export their data, Block this buyer or Lift the block, Erase this person.
4. **Segments.** "N segments, N in use". Chips: Largest first, In use first. Up to 5 cards: name, store and note, buyers now, share of all buyers as a bar, "Used by <codes>" or "Not used yet".
5. **One segment.** Buyers now, money spent together, "N of M take emails", share bar, "A buyer is in it when" and the conditions in words, "Used by" up to 2 discounts or carts, Ask Mishka Automation (when on), "Who is in it now": up to 4 buyers who spent most.
6. **New segment.** Store (All stores), "What the buyers have in common": ready rules with how many fit now (Three orders or more, Bought in the last week, Bought as a guest, Said no to email, Big spenders in one store), the name, and a link "A rule with more conditions, on the big screen". A ready rule already saved is not offered.
7. **Discounts.** Two numbers: Sales with a discount (orders, 30 days) and Given away ("×N back in sales"). Chips: Active N, Planned N, Ended N, All. Up to 5 cards: code or "Automatic", what it gives, store and name, uses, brought, cost, state, and a switch.
8. **New code / Rules of <code>.** One sheet (see Forms).
9. **One discount.** State and when, the switch, the code large (or the QR), what it gives and for whom, Copy and "Show as QR". Plugin point `commerce:mobile:discount` (a share to a chat app). "Brought and cost, 30 days": two bars and a bar a day. "Try it on a cart": Small, Usual, Big (real orders of the store) with the answer ("You save <money>", "Delivery is free for this cart" or why it does not apply) and the total before and after.
10. **Discount menu** (a sheet): Change its rules, Make a copy, Copy the link, Delete it.
11. **More**: the shared sheet of #64.

## Tabs and filters
- One customer: Overview, Notes, About.
- Segments: sort Largest first (default) or In use first.
- Discounts: Active (counts only active; paused ones show in it), Planned (scheduled and draft), Ended, All. Sort: state, then newly made, then sales.
- Pickers as lists: "Which store" and "Who may use it" (Every buyer, First order only, up to 7 segments of the store by size).

## Forms
Each form is a full sheet inside the phone, the gervaz form in a sheet, Save at the thumb.

**New code** (standard; "Rules of <code>" is the same sheet for an existing one without the code and kind).
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Store | list picker | in All stores | "The code works at the checkout of one store." |
| What it gives | choice cards | yes | Percent off (default 10), Money off, Free delivery. |
| Value | number with minus and plus, chips | not for free delivery | Percent 1 to 100, step 5, chips 10, 20, 50. Money from 1 to the store's most (1,000 USD, 100,000 JPY, 4,000 AED), step 5 USD, 500 JPY, 20 AED. |
| The code | text | yes, unless "No code, by itself" | 3 to 20 capital letters and digits, no spaces, not a code of the store. "Make one" builds SAVE10, TAKE5 or FREESHIP plus two letters when taken. |
| No code, by itself | toggle | no | An automatic offer that counts on every cart that fits. |
| Until when | chips | no | No end, 1 week, 2 weeks, 1 month. |
| Who may use it | list picker | yes | Every buyer, First order only, Only <segment>. |
Save: a new `Discount`, active at once, once for each buyer, no cart minimum and no limit. Toast: "<code> works at the checkout now, for <segment> only." Undo. Cart minimum, use limit and tag are changed on #52. Editing saves only what changed: "Saved. The next cart gets the new rules of <code>."

**New segment**
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Store | list picker | in All stores | Every store or one; a money rule needs one store. |
| What the buyers have in common | choice cards | yes | One ready rule; each shows how many fit now. |
| Its name | text | yes | Up to 40 letters, not the name of another segment. |
Save: a `Segment` with one condition. Toast: ""<name>" is saved. N buyers fit right now." Undo.

**Note of the team**: area, up to 300 letters; saving it empty removes the note. Toast "The note on <name> is saved." Undo.

## Actions
- Wide button of a buyer, the first that fits: erased (nothing to do), blocked ("Lift the block"), a return asked for ("Answer the return"), an open cart ("Remind about the cart"), no running code fits ("Make a code for <name>", opens New code for that buyer's segment), the buyer takes no offer emails ("Show the code <code>"), else a code email by group ("Send a thank-you code", "Win back with a code", "Send the welcome code", "A code for order two", "Send a come-back code"); a draft code is started by it. The email opens as a draft; the CMS mailer sends on Send.
- Call: the phone's dialler with the number from checkout; none before a first order. Email: a draft in the buyer's language, only with consent.
- Tags: add one (24 letters, no commas, no repeat), remove one. Undo for each.
- Newsletter switch (records consent with today's date), Tax-exempt (confirm with "Tax number or certificate", required, kept in the note). Undo.
- Store credit: + three steps per currency, Clear; a buyer holds at most half the store's discount maximum. Each asks once ("<name> gets an email by the CMS mailer. To correct it, change the credit again. This cannot be taken back."), writes one `StoreCredit` line and its toast has no Undo.
- Merge a double buyer: offered for the same name or the same street and postcode in the store; confirm "Merge <email> into <name>?", "The orders, the notes and the store credit of both go to <name>. The other sign-in stops working, and both addresses get an email by the CMS mailer. This cannot be taken back."; toast "<email> is merged into <name>. Both got an email." with no Undo.
- Export their data: a zip of the account, orders and consent dates by a job; the notification centre tells when ready.
- Block: confirm with a required reason, added to the note. Lift the block: one press.
- Erase: only when no order is open; confirm "Erase <name>?" ending "This cannot be taken back.", with "Type ERASE to go on"; the toast has no Undo; written to Activity.
- Ask Mishka Automation: on a buyer ("Draft an email to <name>", only with consent) and on a segment ("Email a segment"); the draft lands in the notification centre to accept.
- Discount switch: pause or start (draft and scheduled start now). Share the code (a link that puts it in the cart), Copy, Show as QR. Make a copy (a draft with a new code, "<code>2"). Delete: only when not running; confirm; orders keep their price.
- Segment: "Make a discount for them" opens New code only for that segment.
- Export in the action bar (columns Kind, Name, Store, What, Worth, State). "Start again" resets the four phones.

## States
- Loading: card skeletons in the phone.
- Empty: "No order yet", "No segment is saved", "Nobody is in it yet", "No discount runs", "Nothing is planned", "Nothing has ended yet", "Every ready rule is saved already".
- Pills: buyer groups above; discount Active, Paused, Scheduled, Ended, Draft; order fulfilment and payment pills of #26.
- Errors: the line under the field and the grey wide button that says what is missing.
- All stores: cards name their store; money in lists in one currency; new code and new segment ask for the store first.
- Store admin: everything here belongs to the store; no lock.

## Live
- `commerce:<store>:orders`: spent, orders, last orders, discount uses, brought and cost.
- `commerce:<store>:returns` and `commerce:<store>:carts`: the alerts and the wide button of a buyer.
- `commerce:<store>:plugins`: the review line, the Automation buttons and the slots.

## Rules
Rules of #49, #50, #51 and #52 hold. The phone adds:
1. The wide button of a buyer follows the order in Actions; one buyer shows one wide button.
2. No offer email or Automation draft goes to a buyer without consent.
3. A person with an open order cannot be erased; an erase removes name, email and addresses and keeps the orders.
4. A running discount cannot be deleted; pause it first.
5. A code is 3 to 20 capital letters and digits and unique in its store.
6. Store credit of one buyer stays under its cap; Clear writes a negative entry, never edits the balance.
7. A segment name is unique; a ready rule already saved is not offered again.
8. An action that sends money, an email or buys a label has one confirm and no Undo. Merge, Erase and a change of store credit cannot be taken back and have no Undo.

## Data
Reads: `Customer`, `Address`, `CustomerNote`, `StoreCredit`, `Order`, `OrderLine`, `Return`, `Cart`, `Segment`, `Discount`, `DiscountUse`, `StoreProfile`.
Writes: `Customer` (tags, consent, tax-exempt, blocked, merged, erased), `CustomerNote`, `StoreCredit` (entries), `Segment`, `Discount`.
Aggregates: spent, order count, average; segment size, share and consent count; discount uses, sales and given (30 days). The same aggregates as #49 to #52; `discGiven`, `discUses` and `segs` agree with them.

## How to build it
- No phone LiveViews: the big pages at a narrow width. Discounts and Segments are the gervaz tables as cards with chips; One customer, One segment and One discount are the custom detail templates of #49, #50, #52 in their narrow shape. New code is the standard form in a sheet (the wizard of #51 shortened to one sheet); pickers open as lists.
- Streams and async reads, 4 or 5 rows a load; a detail screen is one read plus one grouped aggregate.
- QR is drawn on the server from the share link. Call and share use `tel:` and the browser share.
- Export of a buyer's data and Erase are Oban jobs.
- Events: `commerce:mobile:customer` (gets the customer, returns cards), `commerce:mobile:discount` (gets the discount, returns lines), and the events of #12 it fires the same way as the big pages: `commerce:customer:before_merge`, `commerce:customer:erased`, `commerce:discount:before_apply` (the cart to try it on).
- Automation: jobs "Draft an email to a buyer" and the workflow "Email a segment" (#22).
- Tests: 390 px, no sideways scroll, 44 px targets; the wide button order; code rules and uniqueness; credit cap; erase refused with an open order; delete refused while running; consent gates; All stores asks for the store.

## Depends on
- #17; pages #48, #49, #50, #51, #52, #64, #65, #66.
- #19 (cards and sheets), #22 (Automation drafts).

## Decisions taken in the design
- One wide button that changes with the buyer, with Call and Email beside it.
- Rare actions (note, merge, export, block, erase) sit in one menu.
- A new code is one sheet with four questions; the cart minimum, use limit and tag stay on #52.
- A new segment on the phone is one ready rule; more conditions are made on #50.
- One discount shows its code large or as a QR, and a cart to try it on (small, usual, big).
- Open: the store credit steps (5, 10, 25 USD) and the cap (half the discount maximum) are sample values; the setting that holds them is not named.
- Open: the ready rules of a new segment are a fixed list here; whether a plugin may add to them (`commerce:segments:fields`) is not drawn.

## Done when
- [ ] Every screen above is reached and used at 390 px wide, and nothing scrolls sideways.
- [ ] The wide button of a buyer matches the order in Actions for each case.
- [ ] A code made on the phone works at the checkout and shows on #51 and #52.
- [ ] The discount switch on the phone and on #51 is the same state.
- [ ] Block, merge, erase and delete ask first and refuse where the rules say.
- [ ] Without Automation or Product reviews, nothing of them shows.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
