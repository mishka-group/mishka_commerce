Page: Payments: how each store is paid
---
Part of #6, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner sets how one store takes money. They connect a provider (each store has its own account and keys), pick which ways to pay the checkout offers and in which order, see how many payments go through and why some fail, and set the few rules of the money. It replaces the payment settings page and the "payment methods" list of the shop platforms people know, in one page.

## Where it sits
- Menu: "Payments" in the Commerce group, with Tax (#37) and Payouts (#53) under it.
- Route: `/admin/dashboard/commerce/payments`.
- Breadcrumb: "Commerce" (opens #23), then "Payments".
- Opens from it: a provider card opens #36 with that provider and store. "The failed orders" and the disputes button open #26. "Where the money goes next" opens #53 and #37.
- Opens it: the menu, the breadcrumb of #36, the "Payments" piece that Mishka Pay lists on #58 and #59, the phone page #68.
- Permission: `admin:dashboard:commerce:payment`.

## What it holds
1. Store pick (`<storepick/>` of #3): a master in All stores picks the one store this page works on. A store admin does not see it.
2. Cloud band, only in Cloud mode: "Mishka Cloud takes N% of what it moves for <store>", the note that the fee is only on payments through a provider and never on cash on delivery or bank transfer, the plan name, and the fee of the last 30 days.
3. Four tiles:
   - Paid through providers: the money of the last 30 days that went through a provider. When a provider was disconnected the note says "<name> takes no new payments".
   - Payments that go through: the success rate of the ways offered now, each way weighed by its share of the payments (a new way counts with weight 1). "n/a" when no way is offered or none has a payment yet.
   - Provider fees: fees of 30 days, with their percent of the sales of 30 days.
   - Ready for the bank: the balance ready for a payout, with "N still settling" under it, or "no new payout builds up" when no provider with an account is on.
4. Card "Providers of <store>", with the "Mishka Pay" plugin mark. One card for each provider Mishka Pay knows: icon, name (a link to #36), status pill, what it is for, three facts (Of the money: its share in 30 days, or "was N%" when disconnected; Fee: percent plus fixed amount, or "None" for a way without a provider; In the bank: "in N days", "weekly" for cash on delivery, "directly" for bank transfer), the account line (masked account, "no account needed", "disconnected" or "not connected for this store") and a "Connect" button on a card that is not on. Under the cards: slot `commerce:payments:providers`.
5. Card "Ways to pay at the checkout", in the order buyers see them. Columns: Move (up, down), Way to pay (icon, name, note), Of the payments (share in 30 days or "New", the provider name, a bar), Go through (percent, amber under 92%), Offer (switch). Under it one tip line: the way that goes through most often, and whether moving it to the top can lift the paid orders.
6. Card "When a payment does not go through": the count of failed payments in 30 days ("Nothing was charged, the stock went back"), a link "The failed orders", one bar for each reason with its count (The bank declined the card; The check of the bank was not finished; Not enough money; Something else); the counts add up to "N payments failed in 30 days" and the tooltip of each gives "N payments, X% of the failed ones", and two switches: "Send a payment link when a payment fails" (on; the link works 24 hours; with Mishka Automation it is a workflow) and "Offer the other ways to pay on the same page" (on).
7. Card "The payment step, as buyers see it": a preview in the main language of the store, right to left when that language is. A cart of the average order of the store plus the first shipping rate, with tax added when prices are without tax. The offered ways are listed with the first one picked, and a warning shows when none is offered. The pay button carries the total. A line says the card form is drawn by the provider, so card numbers never reach the store.
8. Card "Rules of the money" (the same for every provider of the store): four switches, listed under Forms.
9. Card "Disputes and risk": a pill ("N open disputes" or "Nothing open") and four lines: disputes in 30 days with their share of payments, who checks a payment (the provider), payments blocked as risky, and where a dispute is answered (from the order). A button opens the disputed orders on #26.
10. Card "Where the money goes next": Payouts (banked in 30 days, ready now) and Tax (inside the prices or added at the checkout, and in how many places tax is collected).

## Tabs and filters
None. The page shows one store. Import / Export is the export of one store (`<io1/>`), with the columns Provider, State, Way to pay, Offered, Share, Go through.

## Forms
**Connect a provider** (standard form in a drawer; submit "Connect"). Sub text: "For <store>. Other stores keep their own accounts."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Provider | choice cards, one column | yes | Only the providers not connected for this store, each with what it is for. |
| Start in | select | no | "Test mode: no real money" (default) or "Live". Help: in test mode the checkout takes the test cards of the provider; cash on delivery and bank transfer have no test mode. |
| (note) | info | | For a provider with an account the admin signs in on its own page and comes back. Mishka Pay keeps the keys, one set for each store. |
When every installed provider is connected the form holds only a note: a new one comes as a plugin of Mishka Pay. Save connects the provider for this store, in test mode unless "Live" was picked or the provider has no account. Toast: "<provider> is connected for <store> in test mode." (without "in test mode" when live or manual), with Undo.

**Switches** (each a plain store setting, toast "<title>: on now." or "off now." with Undo):
| Switch | Default | What it does |
| --- | --- | --- |
| Take the money when the order ships | off | Until then the amount is only held on the card. |
| Let a signed-in buyer keep the card | on | Kept by the provider, never by the store. |
| Keep the stock for an unpaid order for 3 days | on | For bank transfer and pay-at-a-store orders; after that the order is cancelled and the stock goes back. |
| Show a banner on the shop in test mode | on | So nobody takes a test order for a real one. |
| Send a payment link when a payment fails | on | Email with a link that works 24 hours. |
| Offer the other ways to pay on the same page | on | After a declined card the buyer sees wallets and local ways first. |

## Actions
- Connect a provider (top bar) and "Connect" on a card: connect for this store. Undo.
- Move up, Move down: swap a way with its neighbour. Toast "<way> moved up." with Undo. On the first or last row: "It is the first way to pay already." and nothing changes.
- Offer switch: offer or stop a way at the checkout. Toast "<way> is offered at the checkout." or "... is no longer offered at the checkout.", with Undo. A way of a provider that is not connected refuses: "<provider> is not connected. Connect it first."
- The failed orders, disputes button, Payouts, Tax: only navigate.
- Export: the shared export form of #3.
- All need `admin:dashboard:commerce:payment`.

## States
- Loading: skeleton tiles and cards while the reads run.
- No way offered: the tile shows "n/a", the preview says "No way to pay is offered, so nobody can buy. Turn one on." and the tip says the same.
- Provider pills: Connected (green), Test mode (amber), Disconnected (red, it was on and took payments), Not connected (grey).
- Success pill colour: green, amber under 92%.
- Error: a card whose read fails shows its own line with Retry; a failed connect shows the provider's error in a toast.
- Store admin: sees only their store, no store pick.
- All stores: the page asks the master to pick one store first; nothing is summed over stores here.

## Live
- `commerce:<store>:payments`: a payment that succeeds or fails moves the tiles, the shares, the success rates and the failed count; a provider health change moves its pill; a payout moves "Ready for the bank".
- `commerce:<store>:plugins`: a provider plugin switched or updated adds or removes its card and its ways.

## Rules
1. A store has its own provider accounts and keys. The money goes to the account of that store, never through another store.
2. A way to pay can be offered only when its provider is connected for the store.
3. The first way in the list is picked already at the checkout.
4. The share of a provider is the sum of the shares of its ways.
5. A disconnected provider takes no new payments; its share shows as "was N%".
6. Cash on delivery and bank transfer have no test mode and no provider fee.
7. A failed payment charges nothing and puts the stock back. Each failed payment has one reason, read from the provider; the reason counts add up to the failed count. The failed count of the Overview (#23) and Reports (#25) is the same count, and in All stores it is the sum of the counts of the stores.
8. With "Keep the stock for an unpaid order" on, an unpaid bank transfer order is cancelled after 3 days and its stock goes back.
9. The platform fee of Mishka Cloud is taken only on payments through a provider, never on cash or bank transfer, and shows only in Cloud mode.
10. Money is an integer in minor units with the store currency; the page only formats it.

## Data
- Reads: `StoreProfile` (way order, offered ways, the switches), provider accounts, modes and keys through `MishkaPay.Credentials`, payments, fees, balance and disputes from `mishka_pay` (`list_balance_transactions/3`, `fetch_balance/2`, `MishkaPay.Dispute`), `Order` (way to pay, state) for shares, failed counts and the preview cart, `ShippingRate` (first rate), tax mode for the preview.
- Writes: `StoreProfile` through `Settings.define/3` keys; the connection through `mishka_pay:credentials`.
- Aggregates: one grouped aggregate on `Order` by way to pay and state over 30 days gives shares, success rates and failed count; the reason counts are one count per reason over the same failed payments, with the reason read from `mishka_pay`. The counts of providers on and ways offered are the shared numbers that #42, #38, #55 and #68 also show.

## How to build it
- Shape: card list. The providers are a gervaz table with the MediaGallery template, one card a provider; the health line on the card is a custom part. The ways to pay are a small table with move buttons (drag waits for #19). The preview and the failure bars are Commerce components.
- Every card loads with its own `assign_async`; balance and fees are read from `mishka_pay` and cached for a short time; the page never calls the provider on render.
- About four queries: settings, one grouped order aggregate, the first shipping rate, the dispute count.
- Plugin point `commerce:payments:providers`: a plugin of Mishka Pay adds itself to the list of providers (the shape of `mishka_pay` provider plugins); it gets `%{site_id, providers}` and returns the list with its own provider and ways.
- Connect, disconnect and a change of the offered ways write to Activity (the event log of `StoreProfile`) and fire the resource events of `PluginHook` (`after_save`), so a plugin or a workflow can follow them.
- Tests: connect in test and live, connect of a manual provider, refuse to offer a way of an unconnected provider, reorder with first and last edge, Undo of each change, success rate weighing, failed count against Orders, reason counts add up to the failed count, disconnected share, Cloud band only in Cloud mode, store admin sees one store, a master must pick a store, keys of one store never used for another.

## Depends on
- Stage #6; #21 for cash on delivery and bank transfer as providers.
- Pages: #36, #37, #53, #26, #58, #68.
- #19 for drag to reorder (the move buttons work until then).

## Decisions taken in the design
- The order of the ways is set here only; #36 turns a way on or off but does not reorder.
- The first way in the list is preselected at the checkout.
- A new provider starts in test mode.
- Failure reasons are four groups: declined card, bank check not finished, not enough money, something else.
- A success rate under 92% is shown in amber.
- The reason of each failed payment is read from the provider (its decline code through `mishka_pay`) and counted, never a fixed share.
- "The failed orders" opens #26 on its tab of payments with trouble.
- Open: "Take the money when the order ships" here and "Take the money when the order is placed" on #55 and #57 are the same switch with opposite words; keep one.

## Done when
- [ ] A store connects a sandbox provider in test mode and the card shows "Test mode".
- [ ] A way of an unconnected provider cannot be offered.
- [ ] Moving a way changes the order of the checkout preview and the real checkout.
- [ ] The tiles, the shares and the failed count match the orders of 30 days, and the reason counts add up to the failed count.
- [ ] The Cloud band shows only in Cloud mode and never counts cash or bank transfer.
- [ ] A master in All stores works on one picked store.
- [ ] Every switch has Undo and keeps its value after a reload.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
