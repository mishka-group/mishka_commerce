Page: One return: one return: decide, receive, refund
---
Part of #11, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The support team handles one return from the ask to the money: read the buyer's words and photos, check it against the rules, decide, change how it comes back or what the buyer gets, mark it back, then refund, give store credit or send another one. Every step is one button in the same place. It replaces the return screen plus the refund screen of other shop platforms.

## Where it sits
- Menu: none of its own; it lights "Returns" under "Orders".
- Route: `/admin/dashboard/commerce/returns/:id`.
- Breadcrumb: "Commerce" (#23), "Returns" (#46), then the order number, or "Not found".
- Opens it: a row of #46, the Overview (#23), the return banner of One order (#27), a return on One customer (#49), the bell, "On a phone: selling" (#65).
- Opens from it: the item opens One product (#30); the buyer and the store credit line open One customer (#49); the order opens #27; the toast after "Send another one" opens Fulfilment (#44).
- Permission: `admin:dashboard:commerce:return`; refund and store credit also need `...:refund`.

## What it holds
Head: "Return of <product>"; under it "<buyer> · <reason> · asked <ago>, inside the return time of N days" (or "after the return time of N days", or "the store takes no returns"). Chips: the state pill, "Wants: <money back, another one or store credit>", the store in All stores.

1. A step strip of four: Asked (when); Approved or Declined ("label sent", "comes to the shop", "the buyer keeps it", "waits for you", "the buyer was told"); Came back ("on its way", "the buyer brings it", "on the shelf", "written off", "not needed", "not yet"); Refunded, Store credit or Replaced (the amount, "sent again", "not yet"). Done steps green, the current one amber and pulsing, a decline red.
2. Card "What comes back": "N pieces of M items in the order." The line (swatch, name, variant and SKU, amount and "qty × price"), a link to #30. "In the words of the buyer" with their note. "Photos from the buyer" when they sent some; each opens large.
3. Card "The money": a sub line ("No money moves: the buyer gets another one.", "Store credit, kept on the account of the buyer.", or "Back the way it was paid, <method>."). Rows:
   - The item: its amount.
   - Postage back: "None, the buyer keeps it", "None, brought to the shop", "- <amount>, on the buyer" or "On the store".
   - Postage of the first parcel: "Was free", "<amount>, given back too" (faulty or damaged) or "Kept".
   - Credit note: its number once refunded.
   - A total line: "To refund", "Store credit to give", "Given as store credit" or "Refunded", with the amount (0 for another one).
   - While open, a switch "What the buyer gets": Money back, Another one, Store credit (the last only when the rules allow it).
   - A store credit line when it matters: "<buyer> has <amount> store credit" with what this return adds; a link to #49.
   - Plugin point `commerce:return:money`: another way to give the money back, such as a gift card.
4. Card "What happened", newest first: refunded or given as credit (with the credit note), a replacement on its way, declined, nothing comes back, it came back (back on the shelf or written off), approved (and how), asked to send it back (from the order page, days after ordering, what they chose), the order was delivered (courier, city).
5. Side card "The buyer and the order": the buyer (link to #49, email), the order (link to #27, "N items · total · ordered <ago>"). Facts: Reason, Returns by this buyer ("The first one" or "N so far"), Inside the rules ("Yes, day N of D after delivery"), Chose on their order page.
6. Side card "The way back" (marked as the plugin "Parcel labels"): a line on what travels now. While asked, a switch "How the buyer sends it back": Return label, To the shop (only where pickup is on), Keeps it (only where the rules allow it). Rows by the way: with a label Courier, Postage ("<amount>, the buyer pays" or "The store pays"), Goes to; to the shop How, Postage none, Goes to the shop; kept How, Postage none, Back on the shelf no. A button "Send a label now", "Send the label again", "Send the way to the shop again" or "No label needed".
7. Side card "Write to the buyer": "The emails about this return go out by themselves. This is for anything else." Buttons "Ask for a photo", "Offer to keep it at half price", "Write your own" (a draft in Emails, #54).
8. Plugin point `commerce:return:side`: a card of its own, such as a repair instead of a refund.

## Tabs and filters
None. The page shows one return.

## Forms
No form of its own; each step is a confirm.

**Decline** (a form with a reason; button "Decline", red). Text: "<buyer> gets an email with your reason. The order stays as it is. This cannot be taken back."

| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Reason, the buyer reads it | text area, up to 300 | yes | Placeholder "Such as: the 30 days are over". Over 300: a plain error with the count, nothing is cut. |

Toast "Declined. <buyer> got your reason by email. A declined return cannot be taken back." with no Undo.

"Ask Automation" offers "Suggest a decision" (reads the words and photos against the return rules; a suggestion on the return, the decision stays yours) and "Draft the answer to the buyer" (in the language of the order; a draft you send). Export of this return: Order number, Buyer, Product, Reason, Words of the buyer, Photos, Way back, Money back as, Refund, Credit note, What happened.

## Actions
- The next step button, the same action as the row of #46:
  - Asked, way "label": "Approve": the buyer gets the label; toast says who pays the postage. Undo.
  - Asked, way "to the shop": "Approve": toast "Approved. <buyer> brings <item> to the shop in <city>. No label is needed." Undo.
  - Asked, way "keeps it": "Approve": goes straight to "to settle"; nothing travels. Undo.
  - Approved: "It came back": confirm "Did <item> come back?"; a faulty or damaged item "is written off in Stock", any other "goes back on the shelf: N more to sell". Undo.
  - Came back, money: "Refund <amount>": confirm "Refund <amount>?", "The money goes back the way it was paid. A credit note is made and the buyer gets an email by the CMS mailer. This cannot be taken back." Toast "<amount> is on its way back to <buyer>. A refund cannot be taken back. A new charge is a new order." No Undo.
  - Came back, credit: "Give <amount> store credit": confirm "Give <amount> as store credit?", "<buyer> gets it on their account and pays with it at a next order. No money leaves the store. A credit note is made and the buyer gets an email by the CMS mailer. This cannot be taken back." Toast "<amount> is store credit of <buyer> now. It shows on their customer page. The credit note and the email cannot be taken back." No Undo.
  - Came back, another one: "Send another one": confirm "A new order is made for <buyer> at no charge, linked to <order>. It waits in Fulfilment like any paid order." Undo.
- Decline: only while asked; the form above.
- The two switches: toast "Set to: …" and "As the buyer asked." or "The buyer asked for <x>, so tell them."
- Label button: sends the label or the shop's address and hours again by the CMS mailer; refused before approval ("Approve the return first.") or when closed ("This return is closed.").
- Write to the buyer: each button sends its email (half price offers half the item's amount back); "Write your own" opens a draft. Closed: "This return is closed."
- Plugin point `commerce:return:actions`: a button of its own.

## States
- Loading: skeleton strip and cards.
- Not found: "This return is not here. It belongs to a store you are not looking at, or its order is gone." Link "Back to Returns".
- Pills: the same words as #46 (Needs your answer, Approved, label sent, Approved, to the shop, Back here, to settle, Refunded, Store credit, Replaced, Declined).
- Closed returns show no switches and no next step. A declined return reads as such: the last step "Settled, nothing to settle", money "Declined: no money moves and nothing is sent again.", the way back "Nothing comes back". A closed return hides the label button and the message buttons and shows "Open the buyer" instead.

## Live
- `commerce:<store>:returns`: a buyer's new photo or a step done elsewhere changes the strip, the pill and "What happened".
- `commerce:<store>:orders`: a refund on the order shows in "The money".

## Rules
1. Steps go in order: asked, approved or declined, came back, settled; "keeps it" skips "came back".
2. Decline is possible only while asked, and needs a reason the buyer reads.
3. To refund = item amount, minus the postage back when the buyer pays it with a label and the item was not faulty or damaged, plus the first delivery's postage when it was faulty or damaged. Another one refunds 0.
4. A faulty or damaged item is written off; any other goes back on the shelf when "Put it back on the shelf by itself" is on.
5. Store credit adds to the buyer's `StoreCredit` and is taken off at their next order.
6. Every refund and every credit makes a numbered credit note on the order.
7. "To the shop" only where pickup is on; "Keeps it" and "Store credit" only where the rules allow them.
8. "Inside the rules" counts whole days from delivery to the ask against the days of the rules.
9. A refund goes the way the order was paid, through `mishka_pay`.
10. An action that sends money, an email or buys a label has one confirm and no Undo. A refund, store credit and Decline (the buyer gets the reason by email) have no Undo; Approve, "It came back" and "Send another one" keep theirs. An Undo takes back only its own step: once the return moved on (for example it was refunded), an older Undo leaves it as it is and says so.

## Data
- Reads: `Return`, `ReturnLine`, `Order`, `OrderLine`, `Customer`, `StoreCredit` (balance), `Shipment` (delivered at, courier), the return rules, the payment and credit note from `mishka_pay`.
- Writes: `Return` update (state, wants, way back, decline reason), `StockMove` (back on the shelf or written off), `StoreCredit` entry, `Order` create for a replacement, `OrderEvent` on the order, the refund through `mishka_pay`.
- Aggregates: "Returns by this buyer" is one count on `Return`.

## How to build it
- Shape: custom detail template with the steps and photos; confirms from #3. #3 calls the decide and refund parts "a form in a drawer"; the page has them as confirms with one reason field.
- One read loads the return with its line, order, buyer, credit and shipment.
- Ash actions on `Return`: `:approve`, `:decline`, `:receive`, `:refund`, `:give_credit`, `:replace`; each writes `OrderEvent` and Activity.
- Installer events: `commerce:return:actions`, `commerce:return:money`, `commerce:return:side` (a plugin gets the return and the actor, returns a button, a way to pay back, or a card); `commerce:return:before_accept` (may refuse an approval), `commerce:return:received`, `commerce:refund:before_send` (may refuse a refund), `commerce:refund:sent`.
- Automation triggers: asked, approved, came back, refunded.
- Tests: each next step from each state and way; decline needs a reason; refund arithmetic for buyer-paid, store-paid, faulty and another one; write-off vs restock; credit adds to the balance and makes a credit note; no Undo after a refund or credit; an older Undo pressed after a refund changes nothing; switches limited by the rules; not found for another store; live step.

## Depends on
- #11; #9 for orders and credit notes, #10 for labels, #12 for store credit.
- Pages: #46, #27, #30, #44, #49, #54.
- #21 (refund to cash or bank transfer orders), #22 ("Ask Automation").

## Decisions taken in the design
- One page holds the whole return, from the ask to the money.
- The admin can change how it comes back and what the buyer gets, and the page says when it differs from what the buyer asked.
- Faulty and damaged items are never restocked.
- "Another one" makes a free linked order in Fulfilment.
- "Offer to keep it at half price" is a ready message.
- A refund and store credit have no Undo: the money, the credit note and the email cannot be taken back. A new charge is a new order.
- Open: who may override a return asked after the days; the page shows "No" and still lets it be approved.

## Done when
- [ ] Each state shows the right strip, pill and next step.
- [ ] Decline needs a reason and the buyer gets it.
- [ ] The amount to refund matches the rules for each case.
- [ ] "It came back" restocks or writes off as the rules say.
- [ ] Refund and store credit make a credit note and the buyer's balance moves.
- [ ] "Send another one" makes a free order that waits in Fulfilment.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
