Page: Order flow: the steps an order goes through, open to plugins and workflows
---
Part of #9, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The shop owner decides the steps an order of the store goes through, who does each one and how long it may take. They rename a step, add a step of their own (a quality check, a hand-over to a driver), choose what the buyer sees on the tracking page, and pick the Mishka Automation workflows each step starts. A plugin adds its own steps here too. Where other shop platforms have a fixed list of order states, here the list is open.

## Where it sits
- Menu: "Commerce" > "Extend" > "Order flow".
- Route: `/admin/dashboard/commerce/flow`. The chosen step is in the URL (`?step=packed`).
- Breadcrumb: "Commerce" (opens #23), "Extend" (opens #58), "Order flow".
- Opens it: the step drawer of One order #27 ("Add a workflow on Order flow", with the step chosen); the flow strip of the phone page #69.
- Opens from it: the count under a step opens Orders #26 (the "Placed" step opens the Awaiting payment tab) or Fulfilment #44 on the lane of that step; a plugin badge opens One plugin #59; "Mishka Automation" opens #59 on the Automation plugin; "Where the steps show" opens an order #27, Fulfilment #44 and Storefront #38.
- Permission: `admin:dashboard:commerce:extend` shows the page and allows every change on it.

## What it holds
1. The store choice of #3 (a master on All stores picks one store; the choice is kept across settings pages). A store admin has no choice.
2. Banner when the Automation plugin is off in the store: "Mishka Automation is off in <store>. The steps still work, and no workflow starts at them until the plugin is on again." with "Open the plugin".
3. Four stat tiles:
   - Steps: the count, with "N of the core, M of a plugin, K of the store".
   - Workflows that start: workflows switched on over all steps (0 when Automation is off), with "N switched off", "all of them are on" or "Mishka Automation is off".
   - Paid, not delivered yet: orders waiting at every step between the first and the last, with "N of them after <step>, the most". The number slides.
   - <first step> to <last step>: the real time from placed to delivered in the last 30 days, with the target and "N steps not timed yet".
4. Card "The steps of an order in <store>": a legend (Core, Plugin, This store, each with a tooltip) and a line of step cards from left to right, joined by arrows. Each card: number, icon, name, who does it, target ("within 24 h" or "no target"), the selected card outlined. Under each card: the orders waiting there ("3 orders wait", "No order waits", for the last step "N orders arrived") as a link, a kind badge (Core, the plugin name as a link, or This store) and the workflow count ("2 workflows", "1 of 2 workflows", "No workflow").
5. The plugin point `commerce:order:steps`: "a step of its own, before or after any other, such as a quality check, a hand-over to a driver or a post to an ERP".
6. Card of the selected step: icon, "N. Name", kind pill, "Reached when: ...". Buttons Change, move earlier, move later, delete. A line when the step was renamed, with "Use the first name". A lock line for a core or plugin step. Four tiles: Who does it, Target, Really takes (the real time of the last 30 days, "inside the target", "over the target", "Not known"), Wait here now (with where they are seen: "seen in Fulfilment, To pack").
7. In the same card, "Workflows that start here" with a link to Mishka Automation and "Add a workflow": one switch per workflow, with its note; chips of the workflows added on this page (each can be taken off); "No workflow starts at this step yet. Any workflow can: the step is a trigger in Mishka Automation." Then one switch "The buyer sees this step".
8. Card "Where the steps show": three links, each with the steps drawn small: An order (the steps run along the top of every order), Fulfilment (the lanes with their counts, and the store's own steps), The tracking page (a CMS page in the page builder; "The buyer sees N of M steps").
9. Card "How the flow does": the last 30 days. Two tiles (first to last step against the target; "Slowest step" when a step is over its target, else "Longest wait"), then one bar per step: real time (green inside, amber over) with a target mark, and the words. A tip line names the slowest step and offers "Open <step>".

## Tabs and filters
- No tabs. The store choice (master only) and the selected step are the only choices. The first step selected is the one with the most waiting orders.

## Forms
**Add a step** (standard form in a drawer; submit "Add the step"). Sub: a step of this store only; an order waits at it until someone marks it done, or a workflow does.

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Name | text, up to 24 | yes | "A step already has this name." |
| It comes after | select of the steps | yes | Starts on the selected step (the one before it when the last is selected). |
| Who does it | select | yes | The buyer, The provider, Warehouse team, Packing team, Support team, The courier, Nobody, it happens by itself. |
| Target | number 0 to 720, whole, hours | yes | "How long an order may wait before this step is done. 0 means no target." |
| (note) | info | | The step shows at once on an order and in Fulfilment; the buyer does not see it on the tracking page until that is switched on. |

Save puts the step after the chosen one and selects it. Toast: "<name> is a step of <store> now, after <step>." with Undo.

**Change the step <name>** (standard form in a drawer; submit "Save").

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| Name | text, up to 24 | yes | Help names the first name. "Another step already has this name." |
| Who does it | select | yes | The same list; a value set by a plugin stays in the list. |
| Target | number 0 to 720, whole, hours | yes | "How long an order may wait before it reaches this step. 0 means no target." |

Save writes only what changed. Toast: "<step> is called X and is done by Y and has a target of N hours now." with Undo; nothing changed gives "Nothing changed in <step>."

**Add a workflow to <step>** (standard form in a drawer; submit "Add the workflow"). Sub: it starts each time an order reaches the step; more steps, waits and branches are added in Mishka Automation.

| Field | Kind | Required | Rule or help |
|---|---|---|---|
| What it does | select | yes | Tell the team in the notification centre, Email the buyer, Add a tag to the buyer, Add a task for the support team, Post to the team channel, Ask for a review after 7 days, Send the order to the accounting system, Something else, with a name of its own. |
| Name | text, up to 60 | yes, only for "Something else" | "This step already starts a workflow with this name." |
| (note) | info | | "It is on at once, with a switch of its own." or that it waits until Automation is on. |

Save adds a workflow of Mishka Automation with this step as its trigger. Toast: ""<name>" starts at <step> now." with Undo. A name the step already starts gives an info toast and no change.

## Actions
- Press a step card: selects it.
- Change: opens the form above.
- Move earlier, move later: only for a step of the store. Toast "<step> now comes before <other>." with Undo. A step cannot go before the first step or after the last: a toast says why. On a core or plugin step the buttons are dimmed and a toast says why it keeps its place.
- Delete: only a step of the store. Confirm "Delete the step <name>?": orders then go from the step before straight to the next; the orders waiting at it move on; its workflows stay in Mishka Automation without a trigger. Button "Delete the step" (danger). Toast with Undo.
- Use the first name: takes a rename back, with Undo.
- A workflow switch: on or off for this step, with Undo. A built-in rule shown as a workflow ("Send the tracking link") is the same switch as on Rules #57 and Fulfilment #44; it belongs to the store like every built-in rule; in All stores it is locked ("Each store has its own. Open one store to change it.").
- Take a workflow off (the chip): with Undo.
- The buyer sees this step: a store setting, with a toast.
- Import / Export (#3): one order flow, columns Place, Step, First name, Kind, Who does it, Target in hours, Workflows, Shown to the buyer.

## States
- Loading: skeleton cards while the steps and the times load.
- A step with no history: "Not known", "no order went through yet"; the chart reads "No order yet".
- Automation off: the banner, workflow switches read "Waits: Mishka Automation is off in this store." and the tile says so.
- A plugin switched off for the store: its step leaves the line and every page with it.
- Store admin: one store; a shared built-in switch is locked with the line above.
- All stores: the store choice; the page always shows one store.

## Live
- `commerce:<store>:orders`: the waiting counts under each step and the "Paid, not delivered yet" tile move.
- `commerce:<store>:plugins`: a plugin step appears or leaves; the Automation banner follows the plugin.

## Rules
1. The core steps are Placed, Paid, Packed, Shipped, Delivered. They cannot be moved or deleted, only renamed and given another team and target.
2. A plugin step keeps the place the plugin gave it and leaves when the plugin is switched off for the store (sample: the Warehouse plugin adds "Picked" after Paid).
3. A step of the store can be moved and deleted, never before the first step.
4. Step names are unique in a store (case insensitive), up to 24 characters.
5. A target is a whole number of hours from 0 to 720; 0 means no target. "Over the target" is real time above a target above 0.
6. The waiting count of a step is the same orders as the lane of #44 after it ("Placed" counts orders awaiting payment).
7. Deleting a step never deletes a workflow; the workflow stays in Mishka Automation without a trigger.
8. Each store keeps its own flow; a change in one store changes no other store.
9. A rename shows everywhere the step shows: the order, Fulfilment, emails, workflows and the tracking page.

## Data
- Reads: `FlowStep` (store, place, name, first name, kind core, plugin or store, who, target hours), `StoreProfile` (which steps the buyer sees), `Order` (for the waiting counts), the plugins of mishka_installer (on per store), the workflows of Mishka Automation with a step trigger.
- Writes: `FlowStep` (add, change, move, delete), the tracking-page switch as a setting of the store (`StoreProfile`, one key per step), workflows through Mishka Automation.
- Aggregates: waiting orders per step in one grouped count over `Order` by step; real time per step over the last 30 days from `OrderEvent`, kept by an AshOban job.

## How to build it
- Custom template: a LiveView of Commerce that draws the step cards and the chart with gervaz parts; each form is a gervaz form in `:standard` mode in a drawer. Drag to reorder waits for #19; until then the move buttons.
- One read of the steps with their workflow counts, one grouped count, one read of the 30 day times: three queries a load, all async.
- Installer events: `commerce:order:steps` (a plugin gets `%{site_id, steps}` and returns the steps with its own added, each with id, name, after, who and target); `commerce:order:before_step` (read: a plugin may hold an order at its step); `commerce:order:step_done` (notice).
- Automation: every step is a trigger event (`commerce:order:step_done` with the step id) registered on `automation:trigger_events`; the step "Add a workflow" starts a draft workflow of Mishka Automation for that trigger.
- Tests: core steps cannot move or be deleted; a store step moves and is deleted with Undo; unique names; target limits; a plugin step appears and leaves with its plugin; counts equal the lanes of #44; a workflow added starts when a test order reaches the step; a shared built-in switch is locked for a store admin; store isolation.

## Depends on
- #9; #15 for plugins and Automation; #10 for the lanes.
- Pages: #26, #27, #44, #57, #58, #59, #38.
- #19 (drag to reorder), #22 (Automation trigger and draft workflow).

## Decisions taken in the design
- Five core steps; everything else is a plugin step or a store step.
- A step is chosen by the busiest one when the page opens.
- Targets are hours, whole, up to 720.
- The tracking page shows a step only when its switch is on; Picked is hidden by default.
- A built-in rule can also be a workflow of a step, with one shared switch.
- Seven ready workflows plus one of its own name.
- Open: whether a step of the store can be done by a workflow only, or also by a person in the order page (#27 marks steps done).

## Done when
- [ ] The steps show in order with their kind, team, target and waiting orders, and the counts match #26 and #44.
- [ ] A store step can be added, changed, moved and deleted, each with Undo.
- [ ] Core and plugin steps refuse a move or delete and say why.
- [ ] A workflow added to a step starts when an order reaches it, and its switch turns it off.
- [ ] The buyer switch hides or shows the step on the tracking page.
- [ ] "How the flow does" shows real time against the target and names the slowest step.
- [ ] Switching the Warehouse test plugin off removes its step.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
