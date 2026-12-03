Page: Rules: when this happens, do that
---
Part of #14, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner sees in one place everything the store does by itself: the built-in switches that live on other pages, and the store's own rules of the form "when something happens, if a condition holds, then do something". They make a rule from a template or from scratch, try it on the last orders before trusting it, and see the orders it ran on. It replaces the "flows" or automation apps of the shop platforms people know; the "then" of a rule runs as a workflow of Mishka Automation.

## Where it sits
- Menu: "Rules" under "Extend" (#58).
- Route: `/admin/dashboard/commerce/rules`.
- Breadcrumb: "Commerce" (#23), "Extend" (#58), then "Rules".
- Opens from it: "Open Mishka Automation" opens #59 on the Automation plugin; a run or a hit of "Try it" opens #27; each built-in group opens its page (#55, #44, #40, #46); "Open Extend" opens #58.
- Opens it: the menu, the Automation plugin on #58 and #59 (its "Rules" piece), the phone page #69.
- Permission: `admin:dashboard:commerce:settings`.

## What it holds
1. Store pick (`<storepick/>` of #3) for a master in All stores.
2. Four tiles: Rules on (on of all, built in and own, with "N wait" when some wait for Automation), Your own rules on (of how many made), Your rules ran (times in 30 days), Latest run (how long ago and which rule, or "None yet").
3. Automation band: with Automation on, "The "then" of a rule runs as a workflow of Mishka Automation", that every run is listed there and in Activity, and that the "when" is the same list of events a webhook uses; pill "On in this store". With it off: "Mishka Automation is off in <store>, so your own rules and the cart reminders do not run", that the other built-in rules work without it, and how many rules wait; pill "Off in this store". Button "Open Mishka Automation".
4. Card "Rules of <store>" with "N of M on" and the line "When something happens, if up to three conditions hold, then do up to three steps. Press a rule to see the orders it ran on.": one row for each own rule: a switch, the name, a "Made here" mark for one made on this page, the sentence "When ..., if ..., then ...", and a run line ("Ran N times in 30 days, last <ago>.", "New. It has not run yet.", "It did not run in the last 30 days.", led by "Off." or "Waits for Mishka Automation." when so). Pressing a row selects it. Empty: "No rule of your own yet" with "New rule".
5. Card of the selected rule: name, a line ("Made on this page." or "A rule of <store>." and its runs), a pill (On, Off, Waits), three parts: When (the event in words and its code), If (each condition, or "Always", with "all of them hold" when more than one), Then (each action, "a workflow of Mishka Automation"). Buttons: "Try it on the last orders" (or "Hide the count"), a pencil "Edit this rule", a bin "Delete this rule". The try result, then "Last orders it ran on" (order number, buyer, first item, when; a row opens #27) with a line for older runs or no runs. A note: every run is a run of a workflow, listed in Mishka Automation and in Activity.
6. Card "Start from a template": eight cards (name, the rule as a sentence, why), each opens the new rule form filled in with amounts that fit the store.
7. Card "Built in" with "N of M on": five groups, each with its icon, "N of M on" and a link to the page that owns it. Every switch has a note of what it does; a switch tied to a step of the order flow says so; a cart reminder says when it waits for Automation; every switch is the store's own. Box "Open to plugins" with "Open Extend" and the slot `commerce:rules:parts`.

The built-in switches:
| Group | Switch (page that owns it) | Default |
| --- | --- | --- |
| Orders | Take the money when the order is placed; Cancel an order that is not paid; Archive an order 30 days after delivery; Make an invoice for every paid order (#55) | on, on, on, per store |
| Stock | Hold stock while the buyer pays; Sell what is not on the shelf; Hide a product that is sold out; Warn the team when stock runs low (#55) | on, off, off, on |
| Sending | Email the tracking link; Print the packing slip with the label; Ask for a signature on a costly parcel (#44) | on, on, off |
| Carts | Remind a buyer 1 hour after a cart is left; Remind again after 24 hours, with a code; Remind a last time after 3 days (#40) | on, on, off |
| Returns | Put a returned item back on the shelf; Accept a return that fits the rules by itself (#46) | on, off |

## Tabs and filters
None; the list shows every own rule of the store. Import / Export is the export of the list of rules (`<io1/>`), columns Rule, Kind, When, If, Then, On, Ran in 30 days, Last run.

## Forms
**New rule** (standard form in a drawer; submit "Save the rule"). Sub: "For <store>. The "then" runs as a workflow of Mishka Automation." The store is the one open. In All stores the form starts with a Store field (sub "For the store you pick."), first set to the store of the store pick; the amount follows the currency of the store picked, and after the save the page opens that store. A condition line is What, How and one value field; lines two and three show only when the switch asks for them.
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Store | select, All stores only | yes | The stores of the install with their currency. Help: "The rule works in this store only. Each store has its own rules." |
| Name, for your team | text | yes | Up to 60 characters. Unique among the rules of the store: "A rule already has this name." |
| When | select | yes | The 17 events of Commerce (the webhook list of #60), shown in words. Help: "An event of Commerce. A webhook can listen to the same list." |
| Conditions | switch One, Two, Three | yes | Help: "All of them must hold. The first is needed; pick fewer to take the last line away." |
| What (If), per line | select | yes on line one | Line two is titled "And the second condition", line three "And the third condition". A line the same as one above: "The same condition is already above." | Order total, Way to pay, A product, Buyer, Orders of the buyer, Days on the road, Delivery country, Order. |
| How | select | yes | Follows What: is over / is under; is / is not; is tagged / is in the collection; has no order yet / is tagged; is over; has a note. "Edit the rule" opens with the saved value; a new What shows its own first choice, never an empty select. |
| Amount | number | yes | When What is money: at least 1, at most 10,000,000 in the store currency, whole numbers for a currency without decimals. "At least ..." / "At most ...". |
| Number | number | yes | When What is a count: whole number 0 to 999. |
| Value | text | yes | When What is text: up to 40 characters, with an example. |
| (none) | info | | For "has no order yet" and "has a note": nothing more to fill in. |
| Steps | switch One, Two, Three | yes | Help: "They run one after the other. More steps, waits and branches are added to the workflow in Mishka Automation." |
| What to do, Then also, And last | select | yes on line one | The steps of the store: Hold the order; Tell the team in the notification centre; Email the buyer; Add a note to the packing slip; Add a tag to the buyer; Add a task for the support team; Put the order first in the list to pack; Start a workflow you pick in Mishka Automation; Hide the way to pay Cash on delivery; then any other step the store's own rules already use. A step the same as one above: "This step is already above." |
It opens on "The money arrived", one condition "Order total is over" an amount a few real orders pass, one step. Save adds the rule switched on and selects it. Toast: '"<name>" is on. It is checked each time this happens: <event>.' or, with Automation off, "... It starts when Mishka Automation is on in this store." Undo.

**Edit the rule** (the pencil; the same form, filled with the rule; submit "Save the rule"). Sub: "A rule of <store>. Saved changes count from the next time it runs." The name check leaves the rule itself out. No change: info toast 'Nothing changed in "<name>".' Save toast: '"<name>" is saved: N conditions, N steps.' Undo.

## Actions
- Rule switch: on or off; toast '"<name>" is off. It does nothing until you switch it on again.' or "is on again.", with Undo.
- Try it on the last orders: counts on the orders of #26 where the event happened how many the rule fits, lists up to 6 of them as links, says how many are left out and why, and for an amount rule how many it would fit with half or double the amount. A rule about something an order does not carry says it cannot be counted.
- Edit (pencil): opens "Edit the rule" filled with the selected rule.
- Delete: confirm 'Delete the rule "<name>"?' ("It stops at once. What it already did to orders stays as it is." with its runs). Toast with Undo.
- Built-in switch: the same switch as on its own page; toast '"<title>" is on now, here and on the <page> page.' with Undo. In All stores a switch refuses: "Each store has its own. Open one store to change it."
- Template card: opens the new rule form filled in (the name is left empty when taken).
- All need `admin:dashboard:commerce:settings`.

## States
- Loading: skeleton tiles and rows.
- Empty: "No rule of your own yet" with "New rule".
- Rule pills: On (green), Off (grey), Waits (amber, on but Automation is off).
- A shared built-in switch is drawn paler for a store admin.
- Error: a save refused by a plugin or by Automation shows its reason; the rule is not saved.
- All stores: the master picks one store; rules belong to one store. New rule asks for the store.

## Live
- `commerce:<store>:orders`: a run of a rule on an order moves "Your rules ran", "Latest run" and the run list.
- `commerce:<store>:plugins`: Automation switched on or off changes the band, the pills and the counts.

## Rules
1. A rule has one "when" (an event of Commerce), one to three conditions that must all hold, and one to three steps that run one after the other. The first condition and the first step are required; two lines may not be the same.
2. The "then" of an own rule and the cart reminders run only when Mishka Automation is on in the store; otherwise they wait and count as waiting, not on.
3. A rule name is unique in the store.
4. A rule is checked only on the records the event happened to.
5. Deleting a rule stops it at once; what it already did stays.
6. A built-in switch here and on its page is one value; both always agree.
7. Every built-in rule is a setting of one store, changed by its admin; a master changes it store by store.
8. An amount is in the store currency; a currency without decimals takes whole amounts.

## Data
- Reads: `Rule` (name, when, conditions, actions, on, runs), `Order` for "Try it" and the run list, `StoreProfile` (built-in switches), the plugin state of Automation, `FlowStep` (the step a switch belongs to), `Segment` (a reminder limited to a segment).
- Writes: `Rule` create, update, archive; `StoreProfile` for a built-in switch; the workflow of the rule in Mishka Automation.
- Aggregates: runs in 30 days and the last run per rule from the Automation runs of the rule; the "rules on" count is the shared number #55 and #59 also show.

## How to build it
- Shape: table and form. The rules are a gervaz table (cards in a narrow screen); the new rule is a standard form where When, If and Then are key lists; the built-in groups are a custom template of switches.
- Rules and the selected rule's runs load with `assign_async`; the runs are a stream with a limit.
- About five queries: rules, run counts (one aggregate), settings, the selected runs, Automation state.
- Saving a rule writes a workflow in Mishka Automation with a trigger on the event (`MishkaAutomation.Triggers.heard/3`) and a step for each "then".
- Automation: Commerce lists its 17 events on `automation:trigger_events` and its actions as step types on `automation:step_types` (hold the order, tag a buyer, note on the slip, put first to pack, send a store email).
- Plugin point `commerce:rules:parts`: a plugin adds a condition or an action of its own; it gets `%{site_id, conditions, actions}` and returns both lists.
- "Try it" is one read over the listed orders, no Oban job.
- Tests: new rule per kind of value, one to three conditions and steps, a repeated condition or step refused, edit saves with Undo and counts from the next run, money limits per currency, unique name, Automation off makes rules wait, delete keeps past effects, Undo, try count against Orders, shared switch locked for a store admin, a built-in switch agrees with its page.

## Depends on
- Stage #14; #22 and the trigger and step points of Mishka Automation.
- Pages: #59, #27, #26, #55, #44, #40, #46, #58, #60, #69.

## Decisions taken in the design
- Every own rule runs as a workflow of Mishka Automation, so a rule can do what a workflow can.
- The "when" list is the same list as the webhooks of #60.
- The form holds one to three conditions and one to three steps; more steps, waits and branches go in the workflow.
- Built-in switches are gathered here, not copied.
- Eight templates, with amounts taken from the real orders of the store.
- The page is gated by the `settings` area, because the built-in switches are store settings; making own rules needs no other area.
- A saved rule is edited in the same form as a new one, filled in; the steps offered are the shared steps, "Hide the way to pay Cash on delivery" and the steps the store's rules already use.
- The Sending, Carts and Returns switches are settings of one store, like every other setting (a store is one site).
- Open: "Take the money when the order is placed" here and "Take the money when the order ships" on #35 are one setting with opposite words.

## Done when
- [ ] A rule with three conditions and three steps saves; a repeated line is refused.
- [ ] Edit opens the rule filled in, saves it and Undo brings it back.
- [ ] A rule made from a template saves, runs on the next matching order and lists that order.
- [ ] With Automation off the rule shows "Waits" and runs after it is switched on.
- [ ] "Try it" counts the same orders a tester counts on Orders.
- [ ] A built-in switch changed here is changed on its own page, and back.
- [ ] A store admin cannot change a shared switch.
- [ ] Delete and every switch have Undo.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
