Page: Abandoned carts: carts that were left, and the reminder rule
---
Part of #8, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner and the support team see the carts buyers filled and left, at which step of the checkout they stopped, and what the reminders win back. They set the reminder rule once, send a reminder by hand, and open one cart to look closer. It replaces the "abandoned checkouts" list and the paid recovery apps of other shop platforms with one page and one rule.

## Where it sits
- Menu: "Abandoned carts" under "Orders" (#26). A cart page (#41) lights this entry.
- Route: `/admin/dashboard/commerce/carts`. Tab, filters and search are kept in the URL.
- Breadcrumb: "Commerce" (opens #23), "Orders" (opens #26), "Abandoned carts".
- Opens from it: a row opens One cart (#41, `carts/:id`). "The whole funnel" opens the Overview (#23). The segment link of the third reminder opens Segments (#50) on that segment.
- Opens it: the carts numbers of the Overview (#23), Live view (#24) and Reports (#25), One customer (#49), the bell, "On a phone: selling" (#65) and "On a phone: buyers and offers" (#67).
- Permission: `admin:dashboard:commerce:order`.

## What it holds
1. Header line: in All stores "All 3 stores, money in USD." (the store count is counted), then "A cart counts as left after 30 minutes without a step. N carts can get a reminder right now."
2. Four head numbers, each slides when it changes:
   - Open carts now: the worth of every cart not won back, with "in N carts" under it.
   - Left in 30 days: carts left in 30 days, with "N% of the carts that started" (left divided by left plus orders of the same 30 days).
   - Got a reminder: carts reminded in 30 days, "the rest gave no email".
   - Won back: "N orders", with the sales of those orders.
3. Card "Where they stopped": the last 30 days as one bar of three blocks sized by share: "In the cart", "Delivery step", "Payment step", each with its count and a tooltip "N carts". Under it one line a block with its percent and a hint ("A free delivery threshold shown in the cart moves this the most."). Link "The whole funnel" to #23.
4. Card "The reminders": "Only to buyers who agreed to email. The others are never written to." A pill "N% of the reminded come back" (won back divided by reminded). Three numbered steps, each with a switch:
   - 1, "After 1 hour" (or 4 hours, or a day): a plain reminder with the cart. Choice chips "1 hour", "4 hours", "A day".
   - 2, "After 24 hours" ("After 2 days" when the first goes after a day): a second one, with chips "With the code <code>" and "Without a code". When that code does not run in a store, the line says it goes without a code there.
   - 3, "After 3 days": a last one, only for the buyers of one segment, with a link "Only for: <segment>". Off by default.
   - An on step says how many orders it won back; with Mishka Automation off in the store it adds "Waits: Mishka Automation is off in this store."
   - A stop line: "No reminder goes out by itself now…", "One reminder goes out, then it stops." or "It stops after two.", plus the segment sentence when step 3 is on.
   - Plugin point `commerce:carts:recovery` holding the card "Runs as a workflow of Mishka Automation. Add a step, such as a message on another channel."
5. The list card: saved views, tabs, toolbar, table, empty state, footer.
   - Columns: Who (avatar, name, then the email, "not a customer yet" or "gave no email · <device>"), In the cart (up to three product swatches, the first line's name, "N items · +M more"), Store (only in All stores), Worth, Stopped at (Cart, Shipping, Payment), Left (how long ago), State pill, a "Remind" button on rows that can be reminded.
   - The whole row opens #41.
   - Footer: "A cart is kept for 30 days, then it is deleted with the email in it. A visitor who gave no email cannot be reminded."

## Tabs and filters
- Tabs with counts: "Can be reminded" (open, the default), "Reminded", "No email", "Won back", "All".
- Search "Search an email, a name or a product…": email, customer name, product names of the lines.
- "Stopped at": Stopped anywhere, In the cart, At the delivery step, At the payment step.
- "Device": Any device, Phone, Computer.
- Right of the toolbar: "N carts, <worth>" for what the filters show.
- Ready saved views: "Stopped at payment, no reminder yet"; "Left on a phone at the delivery step" (All, delivery step, phone); "Reminded, stopped at payment". "Save this view" as in #3.
- Sort: the newest left first.

## Forms
No form of its own. Import / Export opens the shared form of #3 in export only mode (carts are not imported). Its columns: Email, Name, Items, Worth, Stopped at, Left, Reminded, Device, Came from. "Ask Automation" offers "Say why carts are left" (a note in the notification centre) and "Write a reminder for each group" (drafts in Emails, nothing is sent).

## Actions
- "Remind N buyers" (top bar): confirm "Send N reminders?", text "Each buyer gets one email with what is in their cart and a link back to it, in the language they shopped in. Buyers who did not agree to emails are skipped. This cannot be taken back." Button "Send". Toast "N reminders sent." with no Undo. With nobody to remind the button reads "Nobody to remind" and says "Every cart with an email got its reminder already."
- "Remind" on a row: confirm "Send a reminder to <buyer>?", "One email with what is in the cart and a link back to it, in the language they shopped in. This cannot be taken back." Button "Send". Toast "A reminder went to <buyer>." with no Undo.
- A step switch: toast "The reminder after 1 hour is on now, in this store." (or off) with Undo.
- A chip of step 1 or 2: toast "The first reminder goes 4 hours after a cart is left, in this store." (and the like); pressing the chosen one says "It is set this way already."
- The Automation card: opens the workflow "Cart was left" in Mishka Automation.
- Permissions: the page and the reminders need `...:order`. The three switches and chips are the store's own: its admin changes them. In All stores they are dimmed with "Each store has its own. Open one store to change it." and a press only repeats that line.

## States
- Loading: skeleton numbers, bar and rows.
- Empty tab: "No cart here" and "This tab is empty."; on "Can be reminded": "Every cart with an email got its reminder."; on "Won back": "No cart won back yet" and "When a reminded buyer pays, the cart lands here with its order."
- Nothing found: "Nothing fits "<text>"." Button "Show all carts" clears search, tab, stage and device.
- Pills: No reminder yet (amber), Reminder sent (blue), No email (grey), Won back (green).
- All stores: a Store column, money in USD at today's rate, the switches still apply to every store.

## Live
- `commerce:<store>:carts`: a new left cart slides into the list, a reminder or a win moves its row to the right tab, the tab counts and the four numbers move.
- `commerce:<store>:orders`: a paid order that came from a reminded cart turns it to "Won back".

## Rules
1. A cart counts as left after 30 minutes without a checkout step.
2. A cart is kept 30 days, then deleted with its email.
3. A reminder goes only to a buyer who agreed to email at the checkout. A cart with no email is never reminded and has no Remind button.
4. Reminders stop after two. A third goes only when step 3 is on, and only to the buyers of its segment.
5. Step 2 carries the code only while that code is active in the store; otherwise it goes without a code.
6. The three switches and the two choices belong to one store; a master changes them store by store, never for all at once. They are the same switches as the "Carts" group on Rules (#57).
7. Reminders run as the workflow "Cart was left" of Mishka Automation; where it is off in a store, no reminder goes out by itself and the page says so.
8. "Won back" counts carts that became an order after a reminder, plus those made into an order by hand on #41.
9. Open carts, won back and their money are the same numbers on #23, #24 and the bell.
10. An action that sends money, an email or buys a label has one confirm and no Undo.

## Data
- Reads: `Cart` (state, stage, device, came from, worth, currency, left at, store), `CartLine` (`Variant`, quantity), `CartReminder` (sent at, by, opened), `Customer` (by email), `Discount` (the code of step 2), `Segment` (step 3), `Order` (won back).
- Writes: `CartReminder` create, `Cart` update (state, reminded). The switches and choices: settings of the store through `Settings.define/3`.
- Aggregates: tab counts, the four head numbers and the three stop blocks from one grouped aggregate on `Cart` over 30 days; the sum of the filter from the same read. `cartsOpen` and `cartsWon` are the shared numbers the Overview reads.

## How to build it
- Shape: gervaz table (filters, tabs with counts, bulk reminder, live rows), with the head numbers and the two cards as a custom template above it. Saved views and export wait for #19; head cards above a table are asked in #19 too.
- One async read for the rows (stream, `:load_more`), one for the numbers. Customer names load in the same read as the rows.
- A reminder is an Oban job per cart that sends through `MishkaCmsCore.Mail` with `about: {Cart, id}`, in the cart's language. The bulk send queues one job per cart.
- Installer events: `commerce:carts:recovery` (a plugin adds a step or a channel to the recovery; it gets the cart and the rule and returns its own card and actions), `commerce:cart:left` (notice, also the Automation trigger "a cart is left").
- Automation: the rule is a ready workflow "Cart was left" (wait, email, wait, email with or without a code). Without Automation the switches stay, the rule waits.
- Tests: tab counts; each filter and search; reminder skipped without consent; no third reminder unless step 3 and segment; code dropped when inactive; store admin cannot flip a switch; master can; 30-day delete job; numbers equal the Overview; All stores column and USD; live insert.

## Depends on
- #8; #9 for the order a cart becomes; #12 for segments and codes.
- Pages: #41, #23, #50, #57, #51.
- #19 (saved views, export, head cards), #22 (the reminder workflow and "Ask Automation").

## Decisions taken in the design
- The reminder rule sits on this page, not on a settings page, and is the same switch as on Rules.
- The reminder rule is one store's own, like every setting; All stores only shows it.
- Three fixed steps: first after 1 hour, 4 hours or a day; second a day later; a last one after 3 days for one segment.
- Recovery runs as an Automation workflow, not a Commerce job of its own.
- Carts are exported, never imported.
- Open: the code of step 2 is one fixed code; the page has no field to pick which discount it carries.
- A sent reminder has no Undo: an email that has left cannot be taken back, so each send asks once first.

## Done when
- [ ] The four numbers and the tab counts match the rows and the Overview.
- [ ] Tabs, search, stage and device combine and stay in the URL.
- [ ] A buyer without consent never gets a reminder, by rule or by hand.
- [ ] A master flips a step and every store follows; a store admin sees the lock line.
- [ ] "Remind N buyers" sends one email per cart in the buyer's language.
- [ ] A cart older than 30 days is gone with its email.
- [ ] A switched-off Automation plugin shows the "Waits" line and sends nothing.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
