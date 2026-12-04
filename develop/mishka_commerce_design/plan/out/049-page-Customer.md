Page: One customer: one buyer with orders, notes, credit and privacy
---
Part of #12, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The support team opens one buyer to answer them: what they ordered, what they left in a cart or want to send back, what they like, and what happened with them. Here the team keeps a note and tags, gives or takes store credit, sets a tax number or "no tax", merges a second account, and answers privacy requests: send them their data, block them, or erase them.

## Where it sits
- Menu: lights "Customers" (#48); it is not a menu link.
- Route: `/admin/dashboard/commerce/customers/:id`. An id that was merged into another buyer opens the buyer that stayed.
- Breadcrumb: "Commerce" (#23), "Customers" (#48), then the name.
- Opens it: a row of #48, the customer card of One order (#27), a member row of Segments (#50), a gift card buyer on Discounts (#51), the phone (#67).
- Opens from it: an order row opens #27; "Find them in Orders" opens #26 searched by the email; a left cart opens #41; a return opens #47; a product they like opens #30; "How tax is counted" opens #37; "Email" opens a draft in Emails (#54); "New order" opens the new order form of #26.
- Permission: `admin:dashboard:commerce:customer`; erase needs `...:erase`.

## What it holds
1. Head: name, sub line (orders and spent so far, with a hint for At risk or Best buyers, or "Signed up and has not bought yet."), group pill, "Here since <date>" or "New today", store chip (All stores only), pills Blocked, No tax, Erased.
2. Banner when blocked: "This buyer is blocked: the checkout does not take an order from this email or address." with "Lift the block". Banner when erased: when, and that the orders stay for the books without a name.
3. Four stat tiles: Orders; Spent ("after refunds"); Average order (with the store's average of 30 days under it); Last order ("quiet for over 45 days", "one order so far", "no order yet", or "buys about every N days").
4. Left column:
   - Orders: the 6 newest. Columns: number and age, items, total, payment pill, fulfilment pill (a pickup order reads To get ready, Ready for pickup, Handed over, as on #26). Link "Find them in Orders".
   - Store credit: the balance (green when above zero), a note, "Add or take away", the 4 newest changes (kind, why, + or - amount, when), "And N older changes. The whole history is in the export." Plugin point `commerce:customer:credit`: another way to earn or spend a balance, such as loyalty points.
   - Open with this buyer (only when there is one): each left cart and each open return, with value or reason, order number and age.
   - What they like: the 5 products bought most, with "N pieces bought".
   - What happened: up to 9 events, newest first: ordered, delivered, got money back, left a cart, asked to send back, said yes to emails, signed up or added by the team, merged, no tax, data sent, erased. Plugin point `commerce:customer:timeline`.
5. Right column:
   - Contact: avatar, name, local name; Email, Also bought as (merged emails), Address, Another address, Country, Language, Pays in. Switch "Takes emails" with its note.
   - Tags and note: tags with a remove cross, "+ Tag", and the note "only your team sees it" (press to edit).
   - Tax: Tax number (or None), Format ("Fits <country>" or "Does not fit <country>"), switch "No tax on their orders", link to #37.
   - On this site: Role (Buyer), Signs in with, Last sign-in, Comments on the blog, Files bought; one line per merged account; "Merge with…".
   - Plugin point `commerce:customer:side`: the Reviews card of the plugin Product reviews when it is on.
   - Their data: Agreed to emails (since when), Their data was sent (when); Send them their data, Block this buyer (or Lift the block), Erase this person.

## Tabs and filters
None. The orders list shows the 6 newest; the full list is #26 searched by email.

## Forms
All are drawers in gervaz standard mode.

**Store credit of <name>** (submit "Save and email <first name>"). Sub: the balance now; spent at the checkout before the card; saving sends them an email by the CMS mailer; it ends with "This cannot be taken back." The form is the only confirm.
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| What to do | segmented | yes | Add (default), Take away. |
| Amount | number, store currency | yes | From the smallest unit (0.01, or 1 for a currency without decimals) to the per-currency cap of a money-off discount. Take away: not more than the balance ("The balance is X: no more can be taken away." or "There is no balance to take from."). Decimals follow the currency. Help: "To correct it, change the credit again." |
| Where it comes from | select, only for Add | no | A refund, kept as credit; A gesture, to say sorry (default); A gift, to say thank you. |
| Reason | text, 120 | yes | For the team and the history, the same word as the refund form of #27. |
Save writes one `StoreCredit` line. Toast: "X store credit for <name>. The balance is Y and comes off their next order." or "X is taken from the store credit of <name>. Y is left.", then "The CMS mailer sent them an email." with no Undo.

**Tax number of <name>** (submit "Save"): Tax number, text 24, empty removes it, checked by the buyer's country (US 9 digits, CA 9 digits with an optional RT and 4 digits, JP T and 13 digits, AE 15 digits, SA 15 digits starting with 3, NO 9 digits with NO and MVA optional; any other country two letters then 6 to 12 letters or digits); the help names the country and an example. Same value: "Nothing changed." Toast with Undo: "The tax number X is saved. It is printed on the next invoices of <name>."

**Note on <name>** (submit "Save"): Note, long text 300, "Only your team sees it. It also shows on their orders." Empty removes it.

**Add a tag**: Tag, text 24, required, no commas, not a tag the buyer has ("This buyer already has that tag.").

**Merge two customers**: the form of #48, with a first field "Merge <name> with", a select of the other buyers of the same store who are not erased (name, email, "guest"). The buyer of this page stays by default unless the other has an account and this one is a guest. The form says "This cannot be taken back."; the toast "<email> is merged into <name>. Both got an email." has no Undo.

**Confirms with a required reason**: "Charge no tax to <name>?" (reason "Why they pay no tax"), "Send <name> their data?" (reason "Why, for the record"), "Block <name>?" (reason "Why, for your team"), "Erase <name>?" (reason "Why, for the record", danger).

## Actions
- Import / Export of this one buyer (#3): Name, Email, Addresses, Orders, Carts, Returns, Tags, Note, Consent dates, Store credit, Tax number, No tax.
- Ask Automation (#3, #22): "Sum up this buyer" (a note on the customer), "Draft an email to them" (a draft in Email), "Suggest segments they fit" (suggestions to tick).
- Plugin point `commerce:customer:actions`: a button of its own.
- Email: a draft in Emails in the buyer's language; without consent: "<name> did not agree to emails. You can still answer about an order from its page."
- New order: the form of #26 with the email filled; refused for a blocked or erased buyer.
- Takes emails switch: on notes consent with today's date; off stops newsletters, order emails still go.
- Remove a tag: toast with Undo. Lift the block: no confirm, toast with Undo.
- No tax switch on: confirm with reason; off: no confirm, toast "Tax is charged on the next orders ... again."
- Send them their data: one file (account, addresses, orders, consent dates) to their email by the CMS mailer; listed in Activity. The confirm ends with "This cannot be taken back."; the toast "The file with the data of <name> is on its way to <email>. ..." has no Undo.
- Block: the reason is added to the note as "Blocked: <reason>"; toast with Undo.
- Erase: refused while an order is not delivered ("... A person can be erased when nothing is open."). Removes name, email and addresses for good, deletes left carts, loses the store credit; orders stay with "Erased buyer". The confirm ends with "This cannot be taken back."; the toast has no Undo. Fires `commerce:customer:erased`.
- After erase every change button says "This person was erased. Nothing is left to change here."

## States
- Loading: skeleton for tiles and cards; each card loads on its own.
- Not found or of another store: the shared not-found state of #3.
- No order: "No order yet. "New order" writes one for them." No product liked: "Nothing bought yet."
- Credit kinds: A refund, A gesture, A gift, Taken away, A merged account, A refund on an order, Spent on an order.
- Store admin: one store. All stores: a store chip in the head; every change acts on the buyer's store.

## Live
- `commerce:<store>:orders`: a new or refunded order of this buyer moves the tiles, the orders list, the timeline and the group pill.
- `commerce:<store>:carts` and `commerce:<store>:returns`: "Open with this buyer" and the timeline.

## Rules
1. Store credit never goes below zero; it is spent at the checkout before the card.
2. Every credit change has a reason and is one ledger line; the balance is the sum of the lines.
3. No tax counts from the next order; orders placed before keep their tax. The reason and date are kept.
4. A tax number must fit the format of the buyer's country, or be empty.
5. Erase is refused while an order is new, on hold, packed, partly shipped or shipped.
6. Erase keeps orders for the books and writes Activity without the erased values.
7. A blocked buyer cannot place an order at the checkout, by email or by address; open orders stay.
8. Merge only within one store and never with an erased buyer.
9. A tag is added once per buyer, compared without case.
10. An action that sends money, an email or buys a label has one confirm and no Undo. Merge, erase, "Send them their data" and store credit changed by hand have no Undo; a wrong credit is corrected by changing the credit again.

## Data
Reads: `Customer`, `Address`, `CustomerNote`, `StoreCredit`, `Order` and `OrderLine` (6 newest, products liked), `Cart` (left), `Return` (open), the CMS user (role, sign-in, blog comments), Activity (`MishkaCmsCore.Activity.RecordEntry`).
Writes: `Customer` (tags, consent, blocked, no tax, tax number, erased), `CustomerNote`, `StoreCredit`, `Cart` (deleted on erase), `Address` (removed on erase).
Aggregates: orders count, spent after refunds, average, last order at, credit balance; one read with the customer.

## How to build it
- Custom detail template of Commerce made of gervaz parts; the orders and addresses are small gervaz tables; forms are gervaz standard forms in a drawer.
- One read for the customer with its aggregates; the orders, the open carts and returns, the liked products and the timeline each in their own `assign_async`.
- Send their data: an Oban job builds the file and mails it through `MishkaCmsCore.Mail` with `about: {Customer, id}`; a mail attachment needs #20.
- Erase: an Ash action in one transaction, then `commerce:customer:erased` (a notice). Merge: `commerce:customer:before_merge` (a plugin may refuse).
- Plugin points: `commerce:customer:actions`, `commerce:customer:credit`, `commerce:customer:timeline`, `commerce:customer:side`; each returns a component and the data it needs.
- Automation trigger event: `commerce:customer:erased` on `automation:trigger_events`. Ask Automation names three jobs, one per task above (proposed `commerce.customer.sum_up`, `commerce.customer.draft_email`, `commerce.customer.suggest_segments`); the draft comes back for a person (#22).
- Tests: credit add and take, take more than the balance refused, decimals per currency, tax number per country, no tax from the next order only, erase refused with an open order, erase keeps orders and removes the values, block refuses checkout, merge within one store, merged id opens the one that stayed, timeline order, permissions, tenant isolation.

## Depends on
- #12; #9 (orders), #8 (carts), #11 (returns), #6 (tax).
- Pages: #48, #26, #27, #30, #37, #41, #47, #50, #54.
- #20 (mail attachment for "Send them their data"), #22 (Ask Automation).

## Decisions taken in the design
- Store credit lives in Commerce as a ledger, with three reasons to add and one to take.
- No tax is a switch with a required reason, from the next order on.
- Block is by email and address, not by card.
- Erase waits until nothing is open, and the store credit is lost with it.
- The page shows the CMS side of the person (role, sign-in, blog comments, files bought).
- Merge, erase and "Send them their data" have no Undo: an email that went out and erased values cannot come back, so each asks once and says "This cannot be taken back."
- Open: stage #12 names `Consent` and `PrivacyRequest` resources that are not in the shared names; this issue keeps consent on `Customer` and the data sent in Activity.

## Done when
- [ ] Tiles, orders, carts, returns and the timeline show the right buyer data.
- [ ] Store credit adds and takes with a reason and never goes below zero.
- [ ] The tax number is checked by country; no tax applies only to new orders.
- [ ] Block stops the checkout for that email and address.
- [ ] Erase is refused with an open order, and otherwise removes name, email and addresses and keeps the orders.
- [ ] "Send them their data" mails one file and is in Activity.
- [ ] A merged id opens the buyer that stayed.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
