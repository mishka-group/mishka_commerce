Stage C11: extend (plugins, developers, Mishka Automation)
---
Part of #1. Needs #9. Pages: #58, #59, #60. What every page shares: #3.

## Goal
Another developer extends the shop without touching it.

## Steps
- [ ] The Extend page over the plugins of mishka_installer: each with its switch per store, its health, what it adds; a plugin's settings form made from its own settings struct.
- [ ] `MishkaCommerce.Events` with every event name once, a table of all events in the docs, and a contract test per plugin kind in the test kit.
- [ ] Developers: API keys with scopes, the JSON:API of the resources, webhooks out with their deliveries and "send again".
- [ ] Mishka Automation: trigger events on `automation:trigger_events`, step types on `automation:step_types` (refund an order, change stock, tag a customer, send an email of the store), ready workflows on `automation:templates`.
- [ ] "Ask Mishka Automation" on the pages that have it: a job name per task, a draft as the answer, absent where Automation is not on (#22).
- [ ] A switched-off plugin leaves no part on any page (a test).

## Done when
- [ ] A test plugin adds a step to the order flow, a filter to Orders, a card to the Overview and a report, and all four go away when it is switched off.
- [ ] A webhook is delivered, fails, and is sent again from the page.
- [ ] A workflow of Mishka Automation starts on "an order is paid" and runs a step of Commerce.
