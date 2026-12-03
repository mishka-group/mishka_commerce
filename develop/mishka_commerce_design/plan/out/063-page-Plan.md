Page: Plan and usage: what a store costs and what it uses
---
Part of #16, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The owner of a store sees what the store costs and what it uses. On Mishka Cloud: the plan, its limits as meters, the bill of this month with its forecast, the bills already paid, the card on file and the two plans side by side, with one button to change the plan. On an own server: the same meters with no limit, the versions that run, where help comes from, and a way to move the store to Mishka Cloud. It replaces the "plan and billing" page of hosted shop platforms, with the fee written in plain words.

## Where it sits
- Menu: "Settings > Plan and usage". On the phone: "More > Settings > Plan" (#69).
- Route: `/admin/dashboard/commerce/plan`.
- Breadcrumb: "Commerce" (#23), "Settings" (#55), then "Plan and usage".
- Opens from: the menu; "Plan and usage" and the plan buttons of One store (#62); "See the plans" in a usage warning of #62.
- Opens from it: the store name in the meters card opens One store (#62); a meter opens Products (#29), Settings (#55), Emails (#54) or Developers (#60); the fee card opens Payouts (#53); a bill drawer opens Payouts (#53); on an own server the move tiles open Products (#29), Orders (#26), Customers (#48) and Settings (#55).
- Permission: `admin:dashboard:commerce:plan` to open and read. Changing the plan, the card or where a store runs needs a master.

## What it holds
1. Store pick (settings pages work on one store): a master chooses the store; a store admin has its own.
2. Read-only banner for a store admin: "You can read everything here" with "Only the owner of this install, a master user of the CMS, changes the plan, the card or where a store runs. Ask them if it is needed."
3. Limit banner (Mishka Cloud, a meter at or close to its limit, no plan change waiting): "<Store> is at N limits of the plan" (or "close to"), the meters with "used of limit", and on Free what the Hosted store plan would give for its monthly price. Button "Move to Hosted store" on Free, "Ask for more room" on Hosted store.
4. Waiting banner (a plan change is chosen): "<Store> moves to <plan> on <day>", what changes that day, button "Stay on <plan>".
5. Hero card. Mishka Cloud: "Plan on Mishka Cloud", a pill (the coming plan and its day, or the limits in short), the plan name "for <store>", its note, and three tiles: Price (a month, for this store), Fee on payments (percent, and the fee on the payments of 30 days through a provider), Next bill on <day> (forecast for this store, and "so far"). Own server: "Self-hosted", "Your own server", and tiles "To Mishka for a sale: Nothing", "Limits: None", "Commerce: <version>".
6. Card "What <store> uses", a pill ("Room on every meter", "Close to N limits", "N limits reached", or "No limits" on an own server). Five meters, each with an icon, a name, a pill ("At the limit" rose, "Close to the limit" amber), the value, "of <limit>" or "no limit", what is left, a line on what happens at the limit, a bar with a mark at 80%, and a button to its page:
   - Products (counts drafts too; "N on sale, N drafts"). At the limit "a new product cannot be added. What is on sale stays on sale." Opens #29.
   - People of the team. At the limit "nobody new can be invited. The people who are in keep their access." Opens #55.
   - Storage, in GB. At the limit "new photos and files are refused. What is stored stays." Opens #29.
   - Emails, 30 days. At the limit "order emails still go out. Marketing emails wait for the next month." Opens #54.
   - API calls, 30 days. At the limit "calls are slowed down for the rest of the day, never the checkout." Opens #60.
   On an own server each meter says "No limit here." and what the Hosted store plan on Mishka Cloud would allow. Then the plugin point `commerce:plan:meters` and a footnote.
7. Card "The bill of <month>" (Mishka Cloud): a sentence with the stores of the install by plan (All stores) or "Of <store> only. A master sees the bill of the whole install.", the days of the month passed. One line per store (All stores) or one line: name, plan and price a month (with the coming plan), "Fee <pct>% on payments through a provider, <from> to <to>: <amount in the store's money>, about <USD>"; a store being set up says "nothing to pay until it opens". Sums: plans for the month, fees in USD at today's rate, "<Month> so far", "Forecast, charged on <day>" with how the forecast is made (plans plus the fees of the last 30 days spread over the month), the plan changes that start with the next bill and their effect a month, and a footnote.
8. Card "The card on file" (Mishka Cloud): "One card pays the bill of the whole install.", the brand and last four digits, expiry, where receipts go, a "Works" pill, and "Change it in the billing of Mishka Cloud".
9. Card "Versions" (own server): Mishka CMS, Mishka Commerce, Mishka Pay, Mishka Installer with the installed version and a pill "Up to date" or "<version> is out"; button "Look for updates".
10. Card "Where help comes from" (own server): The community, Issues and code, The docs, Paid support; each opens its place.
11. Fee card: "The fee, in plain words" (Mishka Cloud) or "No fee to Mishka" (own server), and the link "The fees of the provider are on Payouts".
12. Card "The plans, side by side" (Mishka Cloud): two columns, Free and Hosted store, each with price a month, fee, note, and a pill "This store" or "From <day>". Rows: Fee on payments, Products, People of the team, Storage for photos and files, Emails a month, Digital goods and subscriptions, Your own domain, Backups, Support. Under it the plan action row.
13. Card "Bills already paid" (Mishka Cloud): a small bar chart of the paid months and this month's forecast; a table with the columns Month, Invoice (or "Part of invoice" for one store), Plans, Fees, Total, State, and a footnote that older bills are in the billing of Mishka Cloud.
14. Card "Move <store> to Mishka Cloud" (own server): four tiles (Products, Orders, Buyers with their counts, Settings "All"), three steps (Export here, Check on Mishka Cloud, Point the domain), what it would cost there, and the button "Move to Mishka Cloud".

## Tabs and filters
None. The store pick chooses the store of the meters, the hero and the plan action. In All stores the bill lists every store; pressing a line picks that store ("Now showing the plan and usage of <store>."); a store being set up says it has no usage yet.

## Forms
- No form of its own. The plan change is a confirm (below).
- Export (#3): the shared form, export only, "the plan and usage", columns Meter, Used, Limit, Plan, Fee.

## Actions
- Billing of Mishka Cloud (top, Mishka Cloud): opens the billing of Mishka Cloud. Look for updates (top, own server): "Everything is up to date. Looked just now."
- Move to Hosted store (from Free): confirm "From <day> this store costs <price> a month. The fee on payments stays <pct>%. The limits of Free are lifted that day. Until then nothing changes, and you can take it back." Toast "<Store> moves to Hosted store on <day>, with the next bill." with Undo.
- Move to Free (from Hosted store): refused with a warning that lists each meter over the Free limit ("It can move once these are within the limits."); otherwise a confirm in the same words and a toast with Undo.
- Stay on <plan>: takes the waiting change back. Toast "<Store> stays on <plan>. The next bill does not change." with Undo.
- Ask for more room (Hosted store): opens a request in the billing of Mishka Cloud.
- Change the card: opens the billing of Mishka Cloud; the card is never kept inside a store.
- A paid bill row opens a drawer: "Bill of <month>" (or "The part of <store> in the bill of <month>"), chips with the state and total, sections The bill (Number, For, Paid on, Paid with, Receipt sent to), Store by store (Store, Plan, Fee, Total), Sum (Plans, Fees on payments, Total), a note that provider fees are on Payouts; actions "Download the PDF" and "See Payouts".
- Move to Mishka Cloud (own server): confirm "Products, orders, buyers and settings go in one flow. The shop stays open on this server until you point the domain to Mishka Cloud. Nothing is deleted here." Toast: the move starts with a sign-in on Mishka Cloud.
- Every change needs a master; for a store admin each button shows a lock and answers with the read-only line.

## States
- Loading: skeleton for the hero, meters, bill and table.
- Mishka Cloud and own server show different cards, as listed above.
- Meter tones: purple under 80%, amber from 80%, rose at the limit.
- Bill state pill: Paid (green).
- A store being set up: in the bill "starts when the store opens", costs nothing.
- Error: the billing of Mishka Cloud does not answer: the bill and card cards show an error line with Retry; the meters stay.

## Live
- `commerce:<store>:orders`: the products and emails meters and the fee move as orders come in.
- `commerce:<store>:payments`: the fee of 30 days, the bill so far and the forecast.
- `commerce:<store>:plugins`: meters added by a plugin come and go.

## Rules
1. A plan is chosen per store. A change starts with the next bill, on the first day of the next month, and can be taken back until then.
2. A store moves from Hosted store to Free only when no meter is over the Free limit.
3. At a limit the next one is refused; nothing that exists is taken away. Order emails and the checkout are never stopped by a limit.
4. A meter is amber from 80% of its limit and rose at the limit (used equal to or more than the limit).
5. The fee is a percent of the payments that go through a provider, counted in each store's money and charged in USD; cash on delivery and bank transfers carry no fee; no fee on an own server.
6. A store being set up costs nothing until it opens.
7. Every bill sum is the sum of its rounded lines, so a total always adds up.
8. One card and one invoice a month for the whole install; a store admin sees only its own part.
9. Limits are asked from one module (#16); no page types a limit.
10. Only a master changes the plan, the card or where a store runs.

## Data
- Reads: the limits module of #16 (plan, limits, coming plan); `Product` (all and live), people of the store from `UserPermission`, storage use, mail deliveries of 30 days from the CMS mailer, API calls of 30 days per `ApiKey`; the platform fee from `mishka_pay` (`list_application_fees/3`); the bill, past bills and card from the billing of Mishka Cloud; versions from the install.
- Writes: the coming plan of a store (in the limits module), nothing else.
- Aggregates: one grouped read for the five meters; one sum of the fee for this month and the last 30 days per store; the bill lines are summed from those.

## How to build it
- Shape: custom page of plan cards and use meters; paid bills as a gervaz table (#3). The bill drawer is a custom template.
- The store pick through `MishkaCmsCore.Accounts.AdminSite`. The meters, the bill and the past bills each load with `assign_async`; the Cloud billing read is cached for a short time. About four queries a load.
- Installer events: `commerce:plan:meters` (a plugin gets the store and returns meters `{name, used, limit, unit, what happens at the limit, page}`); following the naming rule, `commerce:plan:before_change` (may refuse) and `commerce:plan:changed` (notice).
- A change is an Activity entry of the CMS; a meter that reaches 80% or its limit sends one notice through `MishkaCmsCore.Notify.deliver/2` to the masters.
- Tests: Cloud and own server views; each meter at 79%, 80% and the limit; move up and back with Undo; move down refused when over Free; Stay cancels; store admin reads and cannot change; All stores bill sums equal the sum of lines; being-set-up store costs nothing; the fee excludes cash and bank transfer; a plugin meter shows and goes when the plugin is off.

## Depends on
- #16; #6 and #21 for the fee; #14 for emails; #15 for API keys.
- Pages: #62, #55, #29, #54, #60, #53, #26, #48, #69.
- Needs: #21 (payment SDK), #20 (core).

## Decisions taken in the design
- Two plans only, Free and Hosted store, side by side in nine rows.
- A plan change waits for the next bill and can be taken back.
- What happens at each limit is written next to its meter.
- The bill shows "so far" and a forecast at the pace of the last 30 days.
- A store admin reads the whole page; only a master changes anything.
- An own server gets versions, help and a move-to-Cloud card instead of a bill.
- Open: the plan prices, limits and the 1% fee are samples, not final (#1).
- Open: where the plan, the bill and the card live (a Mishka Cloud service); none of the resource names covers them.

## Done when
- [ ] On Mishka Cloud the hero, meters, bill, card, plans and paid bills show the right numbers for the picked store and for All stores.
- [ ] On an own server the meters show no limit, with versions, help and the move card.
- [ ] Meters turn amber at 80% and rose at the limit, with the right "at the limit" line.
- [ ] Moving a plan waits for the next bill, can be undone and taken back with Stay.
- [ ] Moving to Free is refused while a meter is over the Free limit.
- [ ] A store admin can read but not change anything.
- [ ] A bill row opens its drawer with the store by store table.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
