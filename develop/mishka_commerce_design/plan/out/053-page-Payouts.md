Page: Payouts: from the sales to the bank
---
Part of #13, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner sees what the payment providers of a store send to the bank: what is ready, what still settles, what reached the bank, and when the next payout leaves. Each payout says which days of sales it holds, less refunds and fees, so the bank statement can be matched. The page reads everything from the payment SDK `mishka_pay` and keeps no second copy of the money.

## Where it sits
- Menu: entry "Payouts" under "Payments" (#35).
- Route: `/admin/dashboard/commerce/payouts`. The view (All, Went through, Problems) and the store a master picked are kept in the URL.
- Breadcrumb: "Commerce" (#23), "Payments" (#35), then "Payouts".
- Opens it: the money tiles of the Overview (#23); the link under the money table of Reports (#25); the phone (#68).
- Opens from it: a payout row opens its drawer; "Orders of these days" in the drawer opens Orders (#26); "Open Payments" in the no-provider banner opens #35; the tip "look at Returns" points to Returns (#46).
- Permission: `admin:dashboard:commerce:payout`.

## What it holds
1. Store pick: a master in All stores picks one store at the top; the page always shows one store, in its currency. A store admin has no pick.
2. Banner when no provider that pays out is connected: "No provider that pays out to the bank is connected for <store>", "No new payout builds up. Money already on its way still arrives, and what is ready still goes out." with "Open Payments".
3. Banner when a payout was sent back: "Payout <no> of X was sent back", "The bank did not take it: the name on the account did not match. The money is back in the balance and waits." with "Check the account and send again".
4. Dark band:
   - Ready for the bank: the available balance ("goes out with the next payout", "paid out today", or "nothing ready yet").
   - Still settling: the pending balance, "payments of the last N days".
   - In the bank, 30 days: the sum of payouts that arrived, "N payouts in the last 30 days".
   - Next payout: the day from the schedule and "About X to <bank account>" (with "if it is at least Y" when a minimum is set). Without a provider: "Last payout" or "No next payout".
   - A path of four steps: The buyer pays (card, wallet or a local way); The provider holds it (N days, against refunds); Fees come off (percent plus fixed, and the platform fee on Mishka Cloud); Your bank (the account).
5. Card "Payouts": a switch All (default), Went through, Problems. Columns: Payout (number), Sales of (one day, a range of days, or "The ready balance" for an early payout), Orders, Fees and refunds (negative, "None" for an early payout), To the bank, State pill. The 8 newest, then "Show all N payouts of 30 days" (and back). Footer: payouts of the last 30 days on the current schedule; older ones are at the provider; each one is written to Activity of the CMS.
6. Card "From the sales to the bank", the last 30 days through providers, as a falling bar: Sales through providers, Refunds, Provider fees, Mishka Cloud fee (Cloud only), Held for the last N days, Paid out. A tip: "Of every 100 sold through a provider, X reaches the bank." and, when refunds are more than fees, "Refunds take more than fees: look at Returns."
7. Side, "Schedule and bank": How often, Held first (days), Smallest payout ("No limit" when 0), Bank account, Paid in (currency), with "Change". A note: the bank account is changed at the provider, with a check that it is yours; Commerce only shows it.
8. Side, "Money that does not pass here": cash on delivery and bank transfer, each with its share of payments and its 30-day amount ("the courier settles weekly", "the buyer pays your account"). Empty: "Every payment of this store goes through a provider."
9. Side, "Held back": a pill ("N disputes" amber, or "Nothing held" green) and For open disputes, Reserve asked by the provider, Refunds not yet taken off.
10. Side, "For your books": "One file with a line for each order in each payout", button "Export for the accountant", and plugin point `commerce:payouts:exports`: an accounting plugin or an ERP connector posts each payout by itself.

## Tabs and filters
- Switch: All, Went through (every state but Sent back), Problems (Sent back).
- Nothing found: "No payout here", on Problems "Every payout reached the bank.", button "Show all payouts".
- No search or date filter: the page holds 30 days; older payouts are at the provider.

## Forms
**Payout schedule** (drawer, gervaz standard form; submit "Save"). Sub: how often the store is paid, and that the provider holds a payment N days first.
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| How often | choice cards | yes | Daily (every working day), Weekly (every Friday), Monthly (on the 1st of each month). |
| Only when there is at least | number, store currency | no | 0 to 9,999,999, decimals by the currency. "A smaller amount waits for the next payout. 0 pays whatever is there." |
Save sends the schedule to the provider through `mishka_pay`. Toast: "Payouts go out <every Friday>, when at least X is ready." or "Nothing changed: payouts still go out ..." with Undo.

## Actions
- Import / Export (#3) of this list: one line per order in each payout: Payout, Order, Day, Amount, Refund, Provider fee, Platform fee, Net, State. "Export for the accountant" opens the same export.
- Pay out now: when something is ready, a warn confirm "Pay out X now?": the whole ready balance goes to the bank today; some providers charge 1% for a payout outside the schedule. Toast: "X is on its way to <bank>. It arrives in 1 to 2 working days." When nothing is ready the button is faded and says "Nothing is ready for the bank right now."
- Check the account and send again: a warn confirm "Send it again?" asking to check at the provider that the account is in the store's legal name. Toast: "The payout is on its way again."
- Press a payout row: a drawer with the number, its days and store, chips (amount, orders), "What is in it" (sales through providers, refunds, provider fees with the rate, the Mishka Cloud fee on Cloud, to the bank; or for an early payout the ready balance and "Fees: taken when each payment was made"), "Where it is" (state, sent, bank account, "On the statement as"), the note that cash on delivery and bank transfer are not in a payout, and the buttons "Orders of these days" (#26) and "Download the statement" (a PDF with a line per order).
- Change: the schedule form.
- Permissions: `...:payout` for the page, the schedule, "Pay out now" and "send again".

## States
- Loading: skeleton band and rows while the SDK reads run.
- No provider: the amber banner; ready money still goes out.
- Payout state pills: On its way (blue), In the bank (green), Sent back (red).
- Provider error: the band shows the last known numbers with an error line and Retry; nothing is invented.
- Store admin: one store. All stores: the store pick; never a sum of stores, since each store is paid to its own bank in its own currency.

## Live
- `commerce:<store>:payments`: a payout that moves (sent, arrived, sent back) updates its row, the band and the banners; a payment that succeeds moves "Still settling".

## Rules
1. A payout is the sales of its days through providers, less refunds, provider fees and, on Mishka Cloud, the platform fee.
2. Cash on delivery and bank transfer are never in a payout and pay no fee.
3. "Pay out now" sends the whole ready balance, never a part.
4. A payout that was sent back returns to the balance and waits until it is sent again.
5. The smallest payout keeps a smaller balance for the next payout; 0 means no limit.
6. The bank account is never changed in Commerce.
7. Every amount comes from the provider through `mishka_pay`; the page stores no copy.
8. The parts of "From the sales to the bank" always add up to the sales.

## Data
Reads (through `mishka_pay`): `fetch_balance/2` (available, pending), `list_payouts/3`, `list_balance_transactions/3` (fee and net per payment, orders per payout), the payout schedule and destination, `list_application_fees/3` on Cloud, `MishkaPay.Dispute` (held for disputes). From Commerce: `Order` (orders of a payout's days, cash on delivery and bank transfer totals), `StoreProfile` (store, legal name).
Writes: the payout schedule and `create_payout/1` at the provider; nothing in a Commerce table.
Aggregates: 30-day sums of refunds and fees from the balance transactions, cached for a short time.

## How to build it
- mishka_gervaz table over a read of payouts from the SDK (a resource with a manual read, not a stored table); the band, path and falling bar are custom template parts above it ("head cards above a table" and export, #19).
- Balance, payouts and the 30-day sums each in their own `assign_async`, from one cached SDK read per kind; the page never calls the provider on each render.
- The export is an Oban job that pages through balance transactions and writes one line per order; the admin is told by `MishkaCmsCore.Notify.deliver/2`. The statement PDF is the same data.
- Plugin point `commerce:payouts:exports`: a plugin gets each payout with its lines (`commerce:payout:paid`, a notice) and posts it to the books.
- Automation trigger events: `commerce:payout:paid` and `commerce:payout:failed` (proposed names).
- Tests against the provider sandbox: balance and payouts read, a payout per schedule, pay out now moves the whole balance, a sent-back payout shows the banner and can be sent again, no provider banner, cash on delivery left out, sums add up, master picks one store, tenant isolation, permission denied.

## Depends on
- #13; #6 (providers per store); #9 (orders).
- Pages: #35, #23, #25, #26, #46.
- #21 (payout schedule, destinations and cash on delivery and bank transfer as offline payment), #19 (head cards, export).

## Decisions taken in the design
- The page shows one store at a time, also for a master.
- Three schedules: daily, weekly on Friday, monthly on the 1st, and a smallest payout.
- The bank account is read only.
- The list holds 30 days; older payouts stay at the provider.
- A row opens a drawer, not a page; "Orders of these days" leads to Orders.
- A payout opens a drawer; its orders open on #26, not one by one.
- Open: the source keeps the schedule and the smallest payout as store settings; a provider such as Stripe keeps the schedule itself. This issue sends the schedule to the provider and keeps only the smallest payout in `StoreProfile`.

## Done when
- [ ] The band matches the provider's balance and payouts in the sandbox.
- [ ] Each payout lists its days, orders, refunds, fees and net, and they add up.
- [ ] Pay out now sends the whole ready balance after a confirm.
- [ ] A sent-back payout shows the banner and goes out again after the confirm.
- [ ] Changing the schedule changes the next payout day.
- [ ] The export has one line per order in each payout.
- [ ] Cash on delivery and bank transfer appear only in "Money that does not pass here".

<!-- design-pictures:start -->
<!-- design-pictures:end -->
