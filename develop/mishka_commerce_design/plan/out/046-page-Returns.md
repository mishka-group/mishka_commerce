Page: Returns: what buyers send back
---
Part of #11, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner and the support team see every return buyers asked for on their order page, why things come back, and what each return waits for: an answer, the parcel, or the money. They answer from the row, set the return rules buyers see, and spot a product or a courier that causes returns. It replaces the returns list and the paid returns apps of other shop platforms.

## Where it sits
- Menu: "Returns" under "Orders".
- Route: `/admin/dashboard/commerce/returns`. Tab, filters and search are kept in the URL.
- Breadcrumb: "Commerce" (#23), "Orders" (#26), "Returns".
- Opens it: the bell, the Overview (#23), Live view (#24), One order (#27), Storefront (#38), One customer (#49), "On a phone: selling" (#65).
- Opens from it: a row opens One return (#47, `returns/:id`).
- Permission: `admin:dashboard:commerce:return`. The money buttons of a row also need `...:refund`.

## What it holds
1. Header line: "All 3 stores, money in USD." in All stores, then "N returns wait for your answer." (or "No return waits for an answer.") and "Buyers ask from their order page; nothing comes back without your yes", ending ", or the rule that says yes for you." when that rule is on.
2. Four head numbers, each slides when it changes:
   - Wait for your answer: returns asked and not answered, "oldest asked <ago>" or "all answered".
   - On the way back: approved returns, "approved, with a label".
   - Came back in 30 days: returns of 30 days, "N% of the orders" (returns divided by the orders of the same days).
   - Refunded in 30 days: money refunded, "returns and other refunds".
3. Card "Why things come back": "The last 30 days, N returns in all." A pill "N% of orders come back", red above 4%. One bar a reason, longest first, with "count · percent". A tip for the top reason (for "Damaged on the way": a stronger box costs less than a refund and a second parcel). Empty: "Nothing came back in the last 30 days." Plugin point `commerce:returns:reasons`: a reason of its own, or a check before a return is taken.
4. Card "The rules buyers see": "Shown on the returns page of the shop and in the order emails." Facts: Days to ask, Postage back, Back on the shelf, A yes without you, The way back, The buyer gets. Button "Change". Two notes: "Each step can start a workflow" (asked, approved, came back, refunded are triggers in Mishka Automation) and "Buyers ask from their order page" with a button "What they see". Plugin point `commerce:returns:ways`: another way to send it back, such as a drop-off point or a courier that collects it.
5. The list card: saved views, tabs, toolbar, table, empty state, footer.
   - Columns: What comes back (swatch, product and variant with "× qty", then order number and "asked <ago>"; a link to #47), Buyer (name, place), Store (All stores), Why (reason, the buyer's words), Wants (what they want, then "label by email", "to the shop" or "keeps it"), Worth, State pill, the next step button.
   - Closed rows are dimmed.
   - Footer: "A return is part of its order: the refund, the stock and the emails all show there too. What was done is in Activity of the CMS."

## Tabs and filters
- Tabs with counts: "Needs an answer" (asked), "On the way back" (approved), "Came back" (received), "Closed" (refunded, replaced, declined), "All". The default is "Needs an answer"; when it is empty the page opens on "On the way back", or "All".
- Search "Search a buyer, an order or a product…": buyer name, order number, product name, the buyer's words.
- Reason: Any reason, Faulty, Damaged on the way, Ordered by mistake, Changed their mind, Came too late, Not as described.
- Wants: Wants anything, Money back, Another one, Store credit.
- Plugin point `commerce:returns:filters`: a filter of its own.
- Right of the toolbar: "N returns".
- Ready saved views: "Faulty, to answer"; "Damaged, on the way back"; "Another one, to answer"; "Store credit". The default view is "Every return".
- Sort: the newest asked first.

## Forms
**Return rules** (standard form in a drawer; submit "Save"). Sub: "The rules of this store. Buyers see them on the returns page of the shop."

| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Days to ask for a return | number, days | yes | 0 to 365, a whole number ("A whole number of days."). Counted from the delivery. 0 means no returns, where the law allows that. Default 30. |
| Who pays the postage back | select | no | The store, always (default); The buyer, unless it was faulty or damaged. |
| Put it back on the shelf by itself | toggle | no | On. When a return comes back and was not faulty or damaged, it is for sale again. |
| Approve by itself | toggle | no | Off. A return asked inside the days, with a reason, gets its label without waiting for you. |
| What a buyer can choose on their order page | title | | |
| Bring it to the shop | toggle | no | On. In a store with pickup at the shop. No label and no postage. |
| Keep it, no need to send it back | toggle | no | On. For an item worth less than the postage back. The buyer gets the money and keeps the item. |
| Store credit in place of money | toggle | no | On. The buyer pays with it at a next order. No money leaves the store. |

Save writes the rules and the returns page of the shop shows them at once. Toast "The return rules are saved. The returns page of the shop shows them now."

Import / Export uses the shared form of #3, with import (rows matched by Order number or Id). Columns: Order number, Buyer, Product, Pieces, Reason, Wants, Way back, Worth, Money back as, Credit note, State, Asked.

## Actions
- Return rules / Change: open the form. In All stores: "Each store has its own return rules. Open one store to change them." and no form.
- What they see: a drawer with the buyer's five steps (opens the order, picks the item and the reason, chooses how it comes back, chooses what they get, follows it), chips for the days and the yes rule, and a note that the order page is a CMS page edited in the page builder.
- The row button is the next step of the return, the same action as on #47:
  - "Approve": no confirm. With a label the buyer gets it and the toast says who pays the postage; "to the shop" needs no label; "keeps it" goes straight to "to settle". Undo.
  - "It came back": confirm; a faulty or damaged item is written off in Stock, any other goes back on the shelf when that rule is on. Undo.
  - "Refund <amount>": confirm "Refund <amount>?", "The money goes back the way it was paid. A credit note is made and the buyer gets an email by the CMS mailer. This cannot be taken back." Toast "<amount> is on its way back to <buyer>. A refund cannot be taken back. A new charge is a new order." with no Undo.
  - "Store credit": confirm ending "This cannot be taken back.", toast ending "The credit note and the email cannot be taken back.", no Undo. "Send another one": confirm, with Undo. All as on #47.
- Permissions: rows and answers need `...:return`; refund and store credit need `...:refund`; the rules need a master.

## States
- Loading: skeleton numbers, cards and rows.
- Empty tab: "No return here" and "This tab is empty."; with filters: "No return in this tab fits the filters."
- Nothing found: "Nothing fits "<text>"." Button "Show all returns" clears search, tab, reason and wants.
- Pills: Needs your answer (amber), Approved, label sent (blue), Approved, to the shop (blue), Back here, to settle (amber), Refunded (green), Store credit (green), Replaced (green), Declined (grey).
- All stores: a Store column and money in USD at today's rate.

## Live
- `commerce:<store>:returns`: a new ask slides in on "Needs an answer"; a decision, a parcel back or a refund moves the row, the tab counts and the head numbers.
- `commerce:<store>:orders`: "Refunded in 30 days" counts refunds made on orders too.

## Rules
1. A buyer asks only from their order page, inside the days after delivery; with 0 days the store takes no returns and no button shows.
2. Nothing comes back without a yes from a person, or the "Approve by itself" rule for a return inside the days with a reason.
3. "Bring it to the shop" is offered only in a store with pickup at the shop.
4. Faulty and damaged items are never put back on the shelf; they are written off in Stock.
5. The postage back is taken off the refund only when the buyer pays it, the item comes back with a label, and it was not faulty or damaged.
6. A faulty or damaged item also gets the first delivery's postage back.
7. Every refund, also as store credit, makes a credit note on the order.
8. The return rules belong to one store; its admin changes them.
9. The rate pill turns red above 4% of orders.
10. An action that sends money, an email or buys a label has one confirm and no Undo. A refund, store credit and Decline (the buyer gets the reason by email) have no Undo; Approve, "It came back" and "Send another one" keep theirs. An older Undo never takes back a refund made after it.

## Data
- Reads: `Return` (state, reason, wants, way back, asked at, store), `ReturnLine` (`OrderLine`, quantity), `Order`, `Customer`, the 30-day refunds from `mishka_pay`.
- Writes: `Return` update (state, wants, way back), `StockMove` on a return back on the shelf or written off, `StoreCredit` entry, the return rules through `Settings.define/3`.
- Aggregates: tab counts and the four head numbers from one grouped aggregate on `Return`; reasons of 30 days from one grouped count; the rate from returns over orders of the same days.

## How to build it
- Shape: gervaz table with tabs with counts and row actions; the two cards and the head numbers are a custom template above it. Saved views and export wait for #19.
- One async read for the rows (stream, `:load_more`), loading the order line, order and buyer in the same query; one for the numbers and reasons.
- The row action calls the same Ash actions as #47 (`:approve`, `:receive`, `:refund`, `:give_credit`, `:replace`).
- Installer events: `commerce:returns:reasons` (a plugin adds a reason or a check; it gets the order line and returns refusals), `commerce:returns:ways` (a way back with its label), `commerce:returns:filters`, `commerce:return:before_accept`, `commerce:return:received`, `commerce:refund:before_send`, `commerce:refund:sent`.
- Automation triggers: a return is asked, approved, came back, refunded.
- Tests: each tab and filter; default tab fallback; rules form limits; store admin refused; days 0 hides the buyer's button; auto approve only inside the days; written-off items not restocked; postage arithmetic; rate pill threshold; live insert.

## Depends on
- #11; #9 for orders, #10 for labels, #12 for store credit.
- Pages: #47, #27, #34, #49.
- #19 (saved views, export, head cards), #22 (return triggers).

## Decisions taken in the design
- The return rules are one store's own; All stores only shows them.
- Six fixed reasons; a plugin adds more through `commerce:returns:reasons`.
- A buyer chooses the way back (label, shop, keep) and what they get (money, another one, credit); the admin may change both on #47.
- "Approve by itself" exists and is off by default.
- Over 4% of orders coming back turns the pill red.
- Open: the stage lists a `ReturnReason` resource; the page has six fixed reasons and a plugin point. Decide if reasons are rows a store edits.

## Done when
- [ ] Tabs, counts and head numbers agree with the rows.
- [ ] Search, reason and wants combine and stay in the URL.
- [ ] The rules form saves and the shop's returns page shows the new rules.
- [ ] A store admin sees the rules and cannot change them.
- [ ] A row's next step does the same as on #47.
- [ ] Reasons and the rate cover the last 30 days.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
