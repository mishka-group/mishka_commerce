Page: On a phone: extend and stores: plugins, order flow, rules, fields, developers, stores, plan
---
Part of #17, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner or the owner of the install, away from the desk. They switch a plugin on or off for a store, update one, change its settings, see where orders wait in the order flow and move a target, switch a rule, check that webhooks arrive and send a failed one again, revoke a key, glance at every store and pause one, and read the plan and its meters. It is Extend (#58), One plugin (#59), Order flow (#28), Rules (#57), Custom fields (#56), Developers (#60), Stores (#61), One store (#62) and Plan and usage (#63) on a narrow screen. Rules and data of those pages hold here; this issue says only what the phone changes.

## Where it sits
- Menu: "More" sheet of the bottom bar (#64). Extend with Order flow, Rules, Custom fields and Developers under it; Settings with Stores (master only) and Plan under it. Chips at the top link sister screens: Order flow, Rules N, Custom fields N; and Stores N, Plan and usage.
- Route: the same routes as the big pages (`/admin/dashboard/commerce/extend`, `.../extend/:id`, `.../flow`, `.../rules`, `.../fields`, `.../developers`, `.../stores`, `.../stores/:id`, `.../plan`) at a narrow width.
- Breadcrumb: none. The header has a back button ("Back to the plugins", "Back to <plugin>", "Back to the stores") or the store tile, the title and the bell.
- Opens from: More on every phone page; the plan line of a new product (#66). From here: a flow step's orders open Fulfilment on #65 or Orders on #64; a setup step of a store opens its screen on #66, #68 or #64; Settings of a store opens #68; "Work in this store" goes to #64 in that store.
- Permission: `admin:dashboard:commerce:extend` (plugins, flow, rules, fields), `admin:dashboard:commerce:developer` (Developers), `admin:dashboard:commerce:store` (Stores, One store), `admin:dashboard:commerce:plan` (Plan).

## What it holds
In All stores every screen starts with a row of store chips: the screen works on the store picked there. Each screen has one wide action at the thumb when there is one.
1. **Extend.** Chips: All N, Off N, Updates N, Library N. Two numbers: "N of M plugins on in this store" and the milliseconds plugins add to a checkout, with a bar split by plugin. Cards: tile, name, the new version when one is out, maker and version, a health dot and line (Off in this store; New, nothing ran yet; On, nothing ran yet; Healthy with runs and time; N errors in N runs), and the switch. A plugin that is part of the core shows a lock in place of the switch. Library cards: name, maker or "made by Mishka", price, what it does, and "Add" or "Ask" (enterprise). A line above the library says a plugin is installed once for the install and each store turns it on.
2. **One plugin.** Tile, name, maker, the switch for this store, what it does, a state pill (On here, Off here, In the library; red when it fails too often), version, "<version> is out", price (library only). "What it adds": up to 3 (1 when an action waits) things such as a card, an order step, a field, with "and N more". A line "Fills N places on the pages, and does its work when <events>". Health: Runs, Errors, A run. A "Settings" row ("N settings for <store> only"). Plugin point `commerce:mobile:plugin` (its newest numbers or a quick action).
3. **Plugin settings sheet.** "For <store> only. Saved as you change them." Switches and numbers with minus and plus. When the plugin is off: "What you set here is kept for the day it is on."
4. **Order flow.** A note "Slowest: <step> takes <time>, the target is <time>" or "Every step is inside its target" (one store only). The steps top to bottom: icon, name, the plugin that added it, who does it and "within <time>" or "no target", how many orders wait ("N wait", "clear", "N unpaid", "N arrived"), and a count of Automation workflows that start there. The open step shows Target with minus and plus, how long it really takes against the target as a bar, "See the N orders", or the workflow names with on or off. Foot: "A new step and the order of the steps are set on the big screen."
5. **Rules.** Group tiles (Orders, Stock, Sending, Carts, Returns, Your own) each "N of M on". A warning when rules are on but wait because Automation is off, with "See why". Built-in rules: name, note (or, in All stores, "Each store has its own. Open one store to change it."), switch. Own rules: name, "When ..., if ..., then ...", "Ran N times in 30 days, last <age>", switch. Foot: a new rule is written on the big screen.
6. **Custom fields.** Record tiles (All fields and each record kind) with counts. Rows: icon, name, Needed, Translated, plugin mark, record and kind with up to 4 choices, "Shows on: ...", a fill bar "N of M filled" (amber when a needed field is missing). Foot: a new field is made on the big screen.
7. **Developers.** Chips: Webhooks N, Failed N, API keys N. Webhooks: arrived in 30 days as a percent and a bar, "N lost of M", "N of M webhooks on"; cards with host, pill (Off, New, Fails often, No answer, Answers), "N% arrived · answers in <time>", the last 14 deliveries as dots, "last <age>", switch. Failed: up to 6 (event, order, host and age, code and tries, "Send again"). Keys: API calls in 30 days (of the plan cap on Mishka Cloud), keys by name and mask, last use and calls, days left, "Revoke". "A key is never shown or made on a phone." with a link "New key" to #60.
8. **Stores** (master). Today for all stores in one currency, orders today, "N of M stores open", a bar of each store's share. Cards: tile, name, today's sales and orders (or "New, no order yet"), host and plan or "own server", state pill, up to 2 marks (address not ready, plan limit, setup steps open, to ship, low on stock) or "Nothing needs a look". A store admin sees a locked card instead (see States).
9. **One store.** Tile, name, host and plan, state pill. Today and 30 days with a bar a day; "Paused: visitors see the products, and nobody can buy." Tiles: To ship, Low on stock, Buyers. Setup: dots, "N of M", the first 2 open steps with "Finish it", or "Every step is done." A plan row.
10. **Plan.** On Mishka Cloud: plan name, pill "Next bill <day>" or the planned move, tiles Plan (a month), Fee (on payments), Next bill (so far). On own server: Fee to Mishka None, Limits None, the Commerce version. Meters (products, staff, storage, emails, API): used, "of N" or "no limit", a bar, and on press what is left and what happens at the limit.
11. **More**: the shared sheet of #64.

## Tabs and filters
- Extend: All, Off, Updates, Library. Rules: the groups and Your own. Custom fields: All fields and one tile per record kind. Developers: Webhooks, Failed, API keys.
- Order flow: one open step at a time; the busiest step opens first.
- Plan: one open meter; the first full one, else the first near its limit, opens first.
- Store chips in All stores on every screen but Stores.

## Forms
No long form on the phone. New steps, new rules, new fields, new keys, new webhooks and new stores are made on the big pages; the phone links there.

**Plugin settings** (a sheet made from the plugin's own settings struct, `:standard`; each change saves at once).
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Each switch setting | toggle | no | Its title and note from the plugin. |
| Each number setting | number with minus and plus | yes | Its own min, max and unit; the step is the min when it divides the span, else a round step of about a fortieth. At the end: "At least N" or "At most N". |
Save: each change writes the store's setting with a toast "<setting>: N <unit> now." and Undo. "Done" closes the sheet.

**Flow step target**: a ladder of 0 (no target), 1, 2, 4, 8, 12, 24, 36, 48, 72, 96, 120, 168, 240, 336, 480, 720 hours; shown in days from 48 hours. Toast "<step> has a target of N hours now." with Undo.

## Actions
- Plugin switch: on or off for this store, with Undo. Refused when the plugin is busy in the store (for example Warehouse or Labels with open fulfilment, Automation with flow steps), with a link to that page. A core plugin stays on: "<name> is part of the core and stays on."
- Update <plugin> to <version>: master only; confirm with what is new; for every store at once, the checkout stays open. The wide button on Extend names the first update and the others after it.
- Add to <store> (library): master only; free or billed by its maker; on in this store, off in the others. Enterprise: "Ask Mishka about it", confirm, nothing installed or billed.
- Rule switch: Undo; a shared rule is locked for a store admin; a built-in rule writes the same setting as its own page.
- Webhook switch: "<host> gets no more events. What happens meanwhile is not sent later." Undo. Send again (one) and "Send all N again" (only to webhooks that are on).
- Revoke a key: confirm 'Revoke the key "<name>"?' with its use in 30 days, "Whatever holds this key gets the answer 401 from now on. The other keys of <store> go on working. This cannot be taken back." Toast "The key "<name>" is revoked. Make a new key for what still needs one." with no Undo.
- Pause the store: confirm with the open orders; visitors see products and "Back soon". Open again: one press. Another store: "Work in this store" moves the whole admin to it.
- Plan (Cloud, master): Move to Hosted store or to Free from the next bill (confirm; Free refused when usage is over its limits), "Stay on <plan>" takes a planned move back, "Billing of Mishka Cloud". Own server: "Look for updates".
- Export in the action bar (columns Kind, Name, Store, State, Version, Last change). "Start again" resets the four phones.

## States
- Loading: card skeletons in the phone.
- Empty: "No plugin is off", "Every plugin is up to date", "The library is empty", "No rule of its own yet", "No field on <record> yet", "No webhook yet", "None of the newest failed", "No API key yet".
- Pills: plugin On here, Off here, In the library; webhook Off, New, Fails often, No answer, Answers; delivery "200, sent again" or "<code>, tried N times"; store state as #61.
- Store admin: Add, Update and the library are locked: "Only the owner of this install, a master user of the CMS, adds a plugin." Shared rules are locked. Stores shows "Stores are for the owner of the install", the admin's own store and links to its Settings, Plan and Plugins. One store is not reachable. On Cloud the plan action reads "Only the owner changes the plan".
- All stores: store chips pick the store each screen works on; Stores counts today in one currency.

## Live
- `commerce:<store>:plugins`: switches, health, updates, the checkout time bar, the settings sheet.
- `commerce:<store>:orders`: orders waiting at each flow step, rule runs, today's sales of the stores, webhook deliveries.
- `commerce:<store>:payments`: the Fee and Next bill tiles.

## Rules
Rules of #28, #56, #57, #58, #59, #60, #61, #62 and #63 hold. The phone adds:
1. Installing, updating and adding a plugin is for a master; a store admin only switches an installed one in the store.
2. A plugin busy in the store cannot be switched off; a core plugin never.
3. A key is never shown or made on a phone; it can only be revoked.
4. A flow target is one of the ladder values; 30 days is the longest.
5. A rule run by Automation waits while Automation is off in the store and says so.
6. A move to Free is refused while any meter is over Free's limit; a plan move starts with the next bill and can be taken back until then.
7. Pause keeps products visible and open orders going; nobody can buy.
8. An action that sends money, an email or buys a label has one confirm and no Undo. A revoked key is the same: one confirm ending "This cannot be taken back.", no Undo.

## Data
Reads: plugins of mishka_installer, `FlowStep`, `Order`, `Rule`, `CustomField`, `RecordType`, `ApiKey`, `Webhook`, `WebhookDelivery`, `StoreProfile`, the plan and usage of #63, the stores of the install (CMS sites).
Writes: plugin state per store (installer), plugin settings through `Settings.define/3`, `FlowStep` (target), `Rule` (on), `Webhook` (on), `WebhookDelivery` (send again), `ApiKey` (revoked), `StoreProfile` (paused), the planned plan move.
Aggregates: plugins on and installed, runs and errors per plugin, orders per flow step, rule runs in 30 days, field fill counts, deliveries arrived and lost, API calls, today's sales per store. The shared counts `plugs`, `plugsOn`, `plugUpd`, `flowSteps`, `rulesOn`, `stores` agree with the big pages.

## How to build it
- No phone LiveViews: the big pages at a narrow width. Extend and the library are the gervaz MediaGallery table as cards; Rules, Custom fields, Developers and Stores are gervaz tables as cards with chips; One plugin, One store and Plan are custom templates in their narrow shape; the order flow is the custom template of #28 drawn as a vertical line of steps; plugin settings are the gervaz form from the plugin's settings struct in a sheet.
- Streams and async reads; one read per screen plus one grouped aggregate.
- Update and install are Oban jobs; the notification centre tells when done. "Send again" queues a delivery job.
- Events: `commerce:mobile:plugin` (gets the plugin, returns cards); the plugin points of the big pages fire the same here.
- Tests: 390 px, no sideways scroll, 44 px targets; store admin locks on every screen; busy plugin refused; ladder ends; Free refused over limits; revoke with no Undo; send again only to webhooks that are on; All stores store chips.

## Depends on
- #17; pages #28, #56, #57, #58, #59, #60, #61, #62, #63, #64.
- #19 (cards and sheets), #22 (Automation workflows on flow steps), #20 (sites of the install).

## Decisions taken in the design
- One list of plugins with one switch each; the library is a chip, not a second menu.
- The order flow is a vertical line; new steps and their order stay on the big screen.
- A flow target moves on a fixed ladder of hours with plus and minus.
- Rules are switches by group; writing a rule stays on the big screen.
- Developers shows connections, never a key; revoke only.
- Stores is for the master; a store admin sees a locked card with their own store.
- Open: the ladder of target hours is fixed here; #28 should say if it is a setting.

## Done when
- [ ] Every screen above is reached and used at 390 px wide, and nothing scrolls sideways.
- [ ] A plugin switched on the phone is the same on #58 and leaves no part when off.
- [ ] A flow target changed on the phone shows on #28.
- [ ] A failed delivery sent again on the phone shows as sent on #60.
- [ ] A store admin cannot install, update, see other stores or change the plan.
- [ ] Pausing a store on the phone stops buying and keeps open orders going.
- [ ] An action that sends money, an email or buys a label asks once, ends its confirm with "This cannot be taken back." and its toast has no Undo. Revoking a key is the same.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
