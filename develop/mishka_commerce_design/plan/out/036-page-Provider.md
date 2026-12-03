Page: One provider: one payment provider of a store: keys, methods, test mode
---
Part of #6, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner opens one provider of one store to see its connection, switch between test mode and live, make a new secret key, see the events the provider sent, turn its ways to pay on or off, and see what it costs and when the money reaches the bank. For cash on delivery and bank transfer it holds the text the buyer is told. It replaces the provider settings screen of the shop platforms people know.

## Where it sits
- Menu: not a menu link; it lights "Payments".
- Route: `/admin/dashboard/commerce/payments/:id` (the id is the provider key, such as `stripe`). The store comes from the link or the store pick.
- Breadcrumb: "Commerce" (#23), "Payments" (#35), then the provider name.
- Opens it: a provider card of #35, the phone page #68.
- Opens from it: an event row opens #27; "Payouts" opens #53.
- Permission: `admin:dashboard:commerce:payment`.

## What it holds
1. Store pick (`<storepick/>` of #3) for a master in All stores.
2. Head: the provider name with a pill, and a line: what it is for, the account (or "no account needed"), the API version it uses, "a plugin of Mishka Pay".
3. Banner when it is off: "<provider> is not connected for <store>" ("Buyers of this store do not see it. Another store that uses it is not touched.") or "<provider> is disconnected from <store>" ("It takes no new payments and its ways to pay are off. The figures below are from the 30 days before. Paid orders stay as they are and refunds for them still work for 90 days.").
4. Four tiles. Connected: Of the money of the store (its share, with the money of 30 days), Payments, 30 days (count, with the percent that go through, or "no check needed" for a way without a provider), Fees, 30 days (with "N% + fixed for each payment" or "no provider fee"), In the bank ("in N days" with the payout schedule, "Weekly" for cash on delivery, "Directly" for bank transfer). Disconnected: the same four as "before", with "none from now on", "no new fees" and "No new payout".
5. Card "The connection" (a provider with an account, when on): a Live / Test mode switch, a test mode note ("the checkout takes the test cards of the provider and no real money moves"), and five lines: Account, Connected (date and by whom), Public key (masked, "Copy"), Secret key (masked, "shown once, when it was made" or "made today", "Make a new one"), Version (the API version).
6. Card "What the provider tells the store" (a provider with an account, when on): a pill ("All answered"), "Send a test event", the webhook address of the store (`https://<store host>/pay/hooks/<provider>`, with copy), and the latest 6 events: event type of the provider, order number, amount and way to pay, how long ago. A row opens #27. A line says older events are in Activity of the CMS.
7. Card "What the buyer is told" (cash on delivery, bank transfer): the text shown at the checkout and in the order email, with "Change", and three lines: Marked as paid (when the courier settles / when the money arrived), Stock (kept for 3 days while the order waits), Limit (cash on delivery: carts up to a set amount; bank transfer: no limit).
8. Card "Ways to pay it brings": one row for each way (name, note, share or "New", success percent or "no payment yet", a switch). Under it: slot `commerce:provider:methods`.
9. Card "What it costs": went through it, payments, provider fees, percent of what it moved, and in Cloud mode the Mishka Cloud fee with the note that the provider takes it with the payment.
10. Card "To the bank" with a link "Payouts": schedule, bank account, ready now (the ready balance split by the share of each provider with an account).
11. Card "What it can do here": a check or a cross for each ability. With an account: refunds from the order, disputes answered here, tax worked out for each cart (only with a tax service), cards kept for the next order, subscriptions and digital goods (later release). Without: marked as paid by hand, refunds by hand, no provider fee and no platform fee, no disputes. Under it: slot `commerce:provider:side`.
12. Card "Used by", master only: every store with its pill for this provider (Connected, Test mode, Disconnected, Not used).

## Tabs and filters
None. Import / Export is the export of this provider (`<io1/>`), columns Payment, Order, Amount, Fee, State, Way to pay, Day.

## Forms
**What the buyer is told** (standard form in a drawer; submit "Save"). Sub: "<provider> in <store>."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Text at the checkout and in the email | text area, 5 rows | yes | Up to 400 characters. Starts with a ready text for the provider (for bank transfer it names the bank account of the store and asks for the order number as the reference). |
Save stores the text for this store and provider. Toast: "The text is saved. New orders show it." with Undo.

The keys of a provider are the settings struct of its plugin (`MishkaPay.Credentials`); this page shows them read only and changes them only through "Make a new one" and the mode switch.

## Actions
- Live / Test mode: toast "<provider> is in test mode. The shop shows a banner." or "<provider> is live. Real payments are taken.", with Undo.
- Send a test payment (with an account): in test mode, a test payment of the average order goes through; toast says it shows in the events, not in the sales. In live mode it refuses: "Switch to test mode first: in live mode a test would move real money."
- Place a test order (no account): a test order with this way is made and marked as a test; not counted in the sales.
- Make a new secret key: confirm "Make a new secret key?" ("The old key stops working at once. Commerce switches by itself; anything else that used the old key has to be given the new one."). Toast "A new secret key is in use. The old one no longer works." No Undo.
- Copy public key, copy webhook address: toast "copied".
- Send a test event: the provider sends one test event and the toast names its answer time.
- Way switch: as on #35; refused with "<provider> is not connected. Connect it first." when off.
- Disconnect: confirm "Disconnect <provider> from <store>?" naming the ways that leave the checkout, the share of 30 days, that no new payout builds up while money on its way still arrives, and that paid orders stay with refunds for 90 days. Toast with Undo.
- Connect for this store (when off): connects in test mode for a provider with an account. Undo.
- All need `admin:dashboard:commerce:payment`. "Used by" is shown to a master only.

## States
- Loading: skeleton tiles and cards.
- Pills: Connected, live (green), Test mode (amber), Disconnected (red), Not connected (grey).
- Webhook pill: "All answered" when no event waits; a failed event turns it red.
- Not connected: the connection and events cards are hidden, the banner and Connect show.
- Error: a failed key change or test shows the provider's error in a toast; the key stays as it was.
- Store admin: their store only; no "Used by".
- All stores: the master picks the store first.

## Live
- `commerce:<store>:payments`: a new payment or event slides into the events list and moves the tiles; a health change of the provider changes the pill.
- `commerce:<store>:plugins`: an update of the provider plugin changes the version line.

## Rules
1. Keys are kept by Mishka Pay, one sealed set for each store, with a test and a live slot.
2. A secret key is shown once, when it is made. A new key ends the old one at once.
3. A test payment is refused in live mode.
4. Test payments and test orders are not counted in the sales.
5. Every provider event is checked with its signature before it is written to an order; the same event twice changes nothing.
6. Disconnect stops new payments only. Paid orders stay; their refunds still work for 90 days; money already on its way still arrives.
7. Cash on delivery and bank transfer keep the stock for 3 days while the order waits; cash on delivery has a cart limit.
8. The platform fee shows only in Cloud mode and only for a provider with an account.

## Data
- Reads: provider mode, account and masked keys through `MishkaPay.Credentials`; inbox events through `MishkaPay.list_events/3`; fees and balance through `mishka_pay`; `Order` (way to pay, total, state) for shares and the latest events; `StoreProfile` (the buyer text, the offered ways).
- Writes: the mode and a new secret key through `mishka_pay:credentials`; the buyer text and offered ways in `StoreProfile`.
- Aggregates: share, payment count and fees of 30 days come from the same grouped `Order` aggregate as #35, filtered to this provider.

## How to build it
- Shape: tabs form made from the plugin's own settings struct (a provider with more settings groups gets a tab each), plus a custom test payment panel. The rest is a detail template; the events and ways are small gervaz tables.
- Every card loads with `assign_async`; the events list is a stream with a limit of 6.
- About four queries: credentials, the order aggregate, the latest events, the settings.
- Plugin points: `commerce:provider:methods` (a plugin adds a way to pay of its own; it gets `%{site_id, provider, methods}` and returns the list), `commerce:provider:side` (a card of its own; it gets the provider and store and returns a component).
- Make a new key and the mode switch write to Activity with the person who did it.
- Tests: mode switch both ways, test payment refused in live, key change ends the old key, the webhook address per store, a signed and an unsigned test event, disconnect keeps refunds, manual provider text saved and shown at checkout, "Used by" only for a master, keys of one store never used for another (sandbox truth test).

## Depends on
- Stage #6; #21 for cash on delivery and bank transfer.
- Pages: #35, #27, #53, #68.

## Decisions taken in the design
- The order of the ways is set on #35 only.
- A new connection starts in test mode.
- Refunds of paid orders keep working 90 days after a disconnect.
- The secret key is never shown again after it is made.
- The buyer text of a manual provider is one text, shown at the checkout and in the email.
- Open: the cash on delivery cart limit is shown but no field sets it.
- Open: the page shows no tabs; say whether a provider's settings struct with several groups should become tabs here.

## Done when
- [ ] A store connects a sandbox account and a test payment shows in the events and not in the sales.
- [ ] A test payment in live mode is refused.
- [ ] Making a new secret key ends the old one.
- [ ] A disconnected provider shows its "before" figures and refunds of its orders still work.
- [ ] The buyer text of bank transfer is saved and shown at the checkout and in the email.
- [ ] "Used by" shows only to a master and lists every store.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
