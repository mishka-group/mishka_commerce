Stage C5: orders (the list, one order, the open order flow)
---
Part of #1. Needs #8. Pages: #26, #27, #28. What every page shares: #3.

## Goal
The shop owner sees every order, does everything to one order from one page, and decides the steps an order goes through.

## Steps
- [ ] Resources: `Order`, `OrderLine`, `OrderEvent` (the timeline, notes included), `FlowStep` (the order flow of a store), `Document` (invoice, credit note); payments and refunds are read from mishka_pay.
- [ ] The order flow as data: steps with who does them and a target time; a plugin adds a step on `commerce:order:steps`; each step can start workflows.
- [ ] Orders as a gervaz table with tabs and counts, filters, bulk actions, live rows, saved views, and New order as a wizard.
- [ ] One order as a detail template: steps, lines, payment, delivery, timeline from Activity, documents.
- [ ] Change this order: one form for lines, address and delivery, with the difference charged by a payment link or refunded; until it is packed.
- [ ] Risk of a payment from the provider, with the hold rule of the store and "release" or "cancel and refund".
- [ ] Test orders: marked, left out of every number, under their own view.
- [ ] Staff notes that can name a CMS user, who gets a notice.
- [ ] Events: `commerce:order:before_place`, `commerce:order:placed`, `commerce:order:paid`, `commerce:order:before_step`, `commerce:order:step_done`, `commerce:order:before_change`, `commerce:order:actions`, `commerce:orders:filters`, `commerce:orders:columns`, `commerce:orders:bulk_actions`.
- [ ] Triggers for Mishka Automation on every step of the flow.

## Done when
- [ ] An order moves through the flow of the store, including a step a test plugin added, and each move shows in Activity and on the Live view.
- [ ] A change that makes an order cheaper refunds the difference in the sandbox; one that makes it dearer sends a payment link (truth test).
- [ ] A high-risk payment is held when the store rule is on and released by a person.
- [ ] A test order changes no number on any page.
