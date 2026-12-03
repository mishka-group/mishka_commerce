Page: On a phone: set-up: shipping, payments, tax, payouts, storefront, emails, settings
---
Part of #17, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner or a shop manager away from the desk checks that the set-up of one store holds and changes the small things: the free delivery line, a rate or a zone, a way to pay, test or live mode, where tax is collected, the payout rhythm, which shop pages and emails are on, the languages and shown currencies, the store's rules and numbers, and the pause. It is Shipping (#42), One shipping zone (#43), Payments (#35), One provider (#36), Tax (#37), Payouts (#53), Storefront (#38), Languages and currencies (#39), Emails (#54) and Settings (#55) on a narrow screen. Rules and data of those pages hold here; this issue says only what the phone changes.

## Where it sits
- Menu: the "More" sheet of the bottom bar (#64): Shipping; Payments with Tax and Payouts under it; Storefront with Languages and Emails under it; Settings. The phone frame, the header and the More sheet are #64.
- Route: the routes of the big pages (`/admin/dashboard/commerce/shipping`, `.../shipping/:id`, `.../payments`, `.../payments/:id`, `.../tax`, `.../payouts`, `.../storefront`, `.../languages`, `.../emails`, `.../settings`) below 980 px wide.
- Breadcrumb: none. The header has a back button ("Back to shipping", "Back to payments", "Back to the storefront", "Back to <zone>", "Back to settings", "Back to payouts") or the store tile, the title and the bell.
- Opens from: More on every phone page; the setup steps and "Settings" of One store on #69. From here: an event row of a provider opens One order on #64; "Add a product" under Search opens New product on #66; "Plan and usage" and "Stores" in the Plan sheet open #69; Payments opens Tax and Payouts by its two tiles; Storefront opens Languages and Emails by two buttons under its chips.
- Permission: `admin:dashboard:commerce:delivery` (Shipping, zone), `...:payment` (Payments, provider, Tax), `...:payout` (Payouts), `...:storefront` (Storefront, Languages, Emails), `...:settings` (Settings). Close the store, Stores and the plan move need a master.

## What it holds
Every setting belongs to one store. In All stores every screen but More starts with a row of store chips; picking one closes any open sheet and drops unsaved fields. Each screen ends with one wide action at the thumb, sometimes with a second button and a line under it.
1. **Shipping.** A dark card "Free delivery at home from": the amount with minus and plus (one step: 5 USD, 500 JPY, 10 AED) or typed, a state ("Shown in the cart", "Never free now", "Not saved yet", "No paid rate at home"), a line on the usual cart ("already goes free" or "is <amount> short"), a bar "N of M parcels went free" and "cost you <gap>". "Zones": "N of M zones deliver, N rates"; one card a zone: home or globe icon, name, share of parcels and the offered prices, and "A parcel costs you <amount>", "Ready for its first parcel", "No rate: buyers there cannot check out" (red) or "Paused: nothing is offered there". A courier card: the couriers of live rates, "Live prices for each cart" or "Live prices are off", and the switch "Ask the courier for the price of each cart". Plugin point `commerce:mobile:couriers`. Wide button "Save: free from <amount>" (or "Save: never free") with Reset, only while a change waits.
2. **One zone.** Tile, "The home zone" or "N countries", "N rates · N% of parcels", pill Delivers or Paused. Three figures (Parcels 30 days, Buyers paid, Couriers cost), a bar of 8 days "days a parcel is on the road", "Rates: N of M offered · N% on time". One row a rate: switch, name, "courier · how long", the price, "+ <amount> for each kg" and "free from <amount>" or "One price, any weight"; a press opens the rate sheet. The countries by name at the foot. Wide button "Add a rate", second "Pause" or "Deliver again".
3. **Payments.** Dark card: "Payments that go through" as a large percent (or "Nobody can pay"), "N ways to pay", the money of 30 days and its fees, a bar of the share of each offered way. Two tiles: Tax ("in N places", "nothing collected" or "A line is at N%", red) and Payouts ("next: <day>", "nothing new" or "One sent back", red). "Providers and ways to pay, N connected": connected first, then disconnected, then the rest. A card: icon, name, pill, "Payment <age> · webhook <age>" or "No payment yet", "Takes no new payments" or what it is for; under a connected one each way with its share, "N% go through" or "Not offered at the checkout", and a switch. Plugin point `commerce:mobile:providers`.
4. **One provider.** Tile, what it is for, account ("No account needed", "Disconnected", "Not connected for this store"), pill. A Live / Test mode switch for a connected provider with an account, and a mode line. Three figures: Of the money, Payments 30 d, Go through (or Provider fee None). "Keys and webhook: All there": Secret key "Kept by Mishka Pay, never shown", Public key "Used by the checkout", Webhook "N events listened to", and "Set on the big screen, never typed on a phone." A way without an account shows instead: Reaches the bank, Marked as paid (by hand, on the order), Refunds (by hand). "Last events" (or "Last orders" for a way without an account): up to 6, event type, age, "order · amount · buyer".
5. **Tax.** Dark card "Tax collected, 30 days" with "in N places", a bar a day for 30 days, a bar "<place> comes close to its line N%" (when nothing is collected or a place is at 85% or more), and a note. Two switches: "Prices include tax", "Tax the delivery too". "Where the store collects": registered places ("<tax>, N% · <tax number or not added yet>", pill Collects), then watched places by percent ("Sold <amount> of <line> · N%", a bar, "Collect").
6. **Payouts.** Dark card: "Next payout, <day>", the amount (ready plus about half of what settles), "About this much, to <bank account>", a state ("Daily", "Weekly" or "Monthly", "One was sent back", "Nothing builds up" with no provider), a split bar and three figures: Ready, Settling N days, On its way. "How often": Daily, Weekly, Monthly. "Payouts: <amount> in the bank, 30 days": a sent back payout on top with "Send again", then up to 6 rows (number, days of sales, net, state pill, "sent <age>"); a press opens the payout sheet.
7. **Storefront.** The shop address and "N of M live" (or "The store is paused"). Chips Pages and "Search, N". Pages: one row a shop page of #38 (name, address, Shown or Not shown, a switch). Search: what visitors typed, words that found nothing first ("nothing found", "N searches in 30 days", "Show <collection>", "Add a product"), then words that show a collection ("Shows <collection> now", "Stop"), then words that found products ("N products found").
8. **Languages.** One card a language, main first: code, name, "Addresses have no prefix", "Addresses: /<code>" or "Hidden, texts are kept", "Main" or "Make main", a switch (not on the main one), bars Products and Fixed texts with percent. "Add a language": up to 3 languages of the CMS as chips and "Others". "A buyer sees prices in: charged in <currency>, always": one row a shown currency (code, a usual price converted, "N% of visitors come from there", switch).
9. **Emails.** "N of M on · N sent in 30 days" and, when DMARC is missing, a "DMARC is missing" button. One row an email of #54: switch, name (a plugin mark on the review email), when it goes, a chip per language (missing in amber), "N sent · N% opened" or "off", and "Test".
10. **Settings.** Store card: tile, name, host, pill Open or Paused. One line of what needs a look, first of: paused, no provider, no zone delivers, a payout sent back, a tax line at 85%, DMARC missing ("· N more"); else "The set-up is complete. See the rest of it". Five group rows: Details (legal name, time zone), Orders and buyers ("Next <prefix>-<n> · N of 8 rules on"), Stock ("Held N min · low under N · N of 4 rules on"), Team ("N people in N roles"), Plan. A pause card: "Pause the store" or "The store is paused", with Pause or Open again.
11. **More**: the shared sheet of #64.

## Tabs and filters
- Storefront: Pages, Search. Emails: All, "Missing a text, N", "Off, N"; while drafts wait one chip "N drafts in <language>". Settings sheets: Details (Name and address, Units and time), Orders and buyers (Orders, Numbers, Buyers), Stock (Rules, Numbers), Team (one chip a role). The rate sheet: Price, Name and time.
- Search words: no hit first, then by searches. Ways: in the order of #35. Store chips in All stores.

## Forms
Every form is a full sheet, one group at a time, the gervaz standard form at a narrow width, Save at the thumb with Reset; with nothing changed the button reads "Done" and the line "A switch is saved the moment you press it." A wrong field moves to its chip with a toast. A switch saves at once with Undo; a number has minus and plus and waits for Save.

**Change the rate / New rate** (#42 rules; "Back to <zone>").
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Price | money, minus and plus | no | 0 to 99999, step 0.5 USD, 50 JPY, 1 AED. "0 makes it free for everyone." |
| Free from a cart of | money, minus and plus | no | 0 to 999999, step 5 USD, 500 JPY, 10 AED. "0 means it is never free." |
| More for each kg | money, minus and plus | no | 0 to 9999. "Leave 0 for one price whatever the weight." |
| Name the buyer sees | text | yes | Up to 40. |
| How long it takes | text | yes | Up to 24, a number and no decimal. |
A line works out what a usual cart of 1.2 kg pays. Courier and zone are shown, not changed. Toasts as #42; no change: "Nothing changed in <rate>." A new rate opens on Name and time; an old one has Delete (confirm of #43).

**Details**: Legal name (text, required, up to 80), Address (area, required, up to 200), Phone (optional, up to 24), Weights (pair of buttons), Time zone (select), Currency (locked: "It cannot change once there are orders."). Toast "The details of <store> are saved."

**Orders and buyers**: the switches of #55 (Orders: take the money when placed, cancel unpaid, archive after 30 days, invoice; Buyers: ask before marketing email, erase after 30 days, one account, only buyers review); Numbers: Cancel an unpaid order after (1 to 14 days, step 1), Prefix (2 to 4 letters or digits, saved in capitals), Next order shown, and "The number itself cannot be set back." Toast "An unpaid order is cancelled after N days now. The next order is <prefix>-<n>."

**Stock**: the four stock switches of #55; Hold stock for (5 to 60 minutes, step 5), Stock is low under (1 to 50 pieces, step 1). Toast "Stock is held for N minutes now. Stock is low under N pieces now."

**Team** (read only): people with the role, what it is for, a "Can" list, "People of the store" (changed in Users of the CMS). **Plan** (read only): see Actions. **One payout** (read only): sales of its days, refunds, provider fees, the Mishka Cloud fee (Cloud only), to the bank, state, bank account, a note that cash on delivery and bank transfer are not in a payout; wide button "Get the statement".

## Actions
- Free line Save: writes "Free from" of the home rate that sets the line (else the first paid home rate). Toast "Delivery at home is free from <amount> now." With no paid home rate every press says to add one.
- Rate and way switches, zone Pause (confirm of #43) and Deliver again, courier live prices: as on the big pages, with Undo. A way of a provider that is not connected refuses.
- Provider: Live / Test mode with Undo; "Send a test event" (no money moves) or "Place a test order" (marked as a test, not in the sales); Disconnect (confirm of #36); "Connect <provider>": in test mode, "You sign in on the page of the provider. No key is typed here."
- Tax: "Prices include tax" and "Tax the delivery too" with Undo; Collect with the confirm of #37.
- Payouts: How often saves at once ("Payouts go out every Friday."); "Pay out <amount> now" with the confirm of #53 (faded "Nothing is ready yet" when nothing is); "Send again" with the confirm of #53.
- Storefront: a page switch with Undo; Cart or Checkout asks first (#38). "Show <collection>" makes a search for that word show the collection; "Stop" takes it back. "View the shop" opens the shop in a new tab.
- Languages: Make main (confirm of #39); the switch hides a language from visitors (its addresses lead to the main pages, texts kept); on a language just added it is Remove (confirm of #39). A chip adds a language: "<language> is added. N products wait for their texts." A currency switch with Undo.
- Emails: switch with Undo, "Order confirmed" and "Your refund is sent" ask first (#54); "Test" sends to the reader's own address; "Ask Mishka Automation" (Automation on, texts missing in the second language): drafts land in the list; "Accept N drafts" saves them, "Discard" changes nothing.
- Settings: Pause (confirm naming the open orders) and Open again (no confirm), as #55. A switch with Undo. Plan sheet, master: "Stores", "Change the plan" (Cloud) or "Move to Mishka Cloud" (own server), both pointing to Plan and usage, and "Close the store" (confirm with the typed store name; then "Closing asks the owner of the store to confirm by email first. Nothing has changed yet."). A store admin sees these three locked with "Only the owner of this install, a master user of the CMS, can do this. Ask them if it is needed."
- Export in the action bar: "what the four phones show", file `phone-set-up`, columns Screen, Setting, Value, State.

## States
- Loading: card skeletons in the phone.
- Empty: "No zone yet" (a zone is made on the big screen), "No rate yet", "No payment yet", "No place yet", "No payout yet" (the first goes out <day>), "Only <currency>", "Every text is written", "Every email is on".
- Pills: zone Delivers, Paused; provider Live, Test mode, On (no account), Disconnected, Not connected; tax Collects; payout On its way, In the bank, Sent back; store Open, Paused; page Live, Draft.
- Store admin: their store only, no chips; Close, Stores and the plan locked with the line above.
- All stores: the store chips; money in the picked store's currency; nothing is summed.

## Live
- `commerce:<store>:payments`: the success percent, the shares, provider pills and events, the payout card and rows.
- `commerce:<store>:plugins`: couriers, provider plugins, the review email, the Automation button and the two slots.
- `commerce:<store>:orders`: sent counts of Emails, the next order number and the open orders of the pause confirm.
- `commerce:<store>:store`: Open or Paused on Settings and Storefront.

## Rules
Rules of #35 to #39, #42, #43, #53, #54 and #55 hold. The phone adds:
1. A key is never typed or shown on a phone; a provider is connected on its own sign-in page.
2. A change waits as a draft of that phone and that record until Save; another store or Back drops it.
3. Every phone change is the change of the big page, with the same events and Undo.
4. A number moved by minus and plus never leaves its limits; a typed value outside them is refused at Save with its range.
5. Nothing needs a horizontal scroll; every control is at least 44 px.
6. An Automation draft is saved only when a person accepts it.

## Data
Reads, writes and aggregates are those of #35 to #39, #42, #43, #53, #54 and #55; nothing is read only for the phone. The shared counts `zones`, `rates`, `provs`, `ways`, `langs` and the emails of 30 days agree with the big pages. Payments, balances, payouts and tax come from `mishka_pay`. The Settings needs line reads the counts the Settings tiles already read (#55).

## How to build it
- No phone LiveViews: the big pages at a narrow width. Zones, providers, rates, payouts, shop pages, languages, currencies and emails are gervaz tables in card form with chips; every drawer form of a big page becomes a full sheet (standard mode); the dark head cards are the head cards of #19.
- Streams and async reads; one read per screen and one grouped aggregate; provider reads cached as on #35.
- Pay out now, the payout statement and Automation drafts are Oban jobs; the notification centre tells when done.
- Events: `commerce:mobile:couriers` (gets `%{site_id}`, returns a courier card with its labels and tracking) and `commerce:mobile:providers` (gets `%{site_id, providers}`, returns a provider of its own, a plugin of Mishka Pay); the plugin points and events of the big pages fire the same here.
- Automation: the job "draft the missing email texts" of #54 (#22).
- Tests at 390 px: free line steps and limits; rate sheet checks per chip; refuse a way without a provider; no key field anywhere; payout confirm; Cart or Checkout asks first; hide and Remove of a language; draft accept and discard; pause and open; store admin locks; store chips drop drafts.

## Depends on
- #17; pages #35, #36, #37, #38, #39, #42, #43, #53, #54, #55, #64, #66, #69.
- #19 (cards, sheets, head cards), #21 (provider, tax and payout reads), #22 (Automation drafts).

## Decisions taken in the design
- The number that matters is on top of each screen: the free line, the success percent, the next payout, tax of 30 days.
- A setting is a plain switch saved at once; a number or a text waits for Save in a sheet.
- Keys stay on the big screen; the phone only shows that they are there.
- New zones, new currencies and page edits stay on the big screen.
- Locked items show their reason, never hidden.
- The Orders switches are the five of #55, the risk hold included; the count "N of M rules on" is counted from the list.
- Open: the phone hides a language with a switch and adds one in one press; #39 has neither. The Search chip maps a word to a collection; #38 has no such setting.
- A shop page reads Shown / Not shown as on #38. A provider pill says its mode (Live, Test mode) or On for a way with no provider; #35 says Connected for the same state.
- Open: Payouts sets the schedule with a three-way switch and no smallest payout; #53 uses a form.

## Done when
- [ ] Every screen above is reached and used at 390 px wide, and nothing scrolls sideways.
- [ ] A free line, rate or way changed on the phone shows the same on #42, #43 and #35.
- [ ] No screen offers a field for a key.
- [ ] Pay out now, Send again, Collect and Disconnect ask first.
- [ ] A store admin cannot close the store, open Stores or change the plan.
- [ ] Automation drafts change nothing until accepted.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
