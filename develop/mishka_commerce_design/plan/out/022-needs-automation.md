Needs: what Mishka Automation gives and must add
---
Part of #1, a step of #4 and #15.

Commerce has no AI and no workflow engine of its own. Mishka Automation is an optional dependency: Commerce compiles and runs without it, and where it is not on for a store, nothing of it shows.

## What exists and is used
- Trigger events on `automation:trigger_events`, announced with `MishkaAutomation.Triggers.heard/3` (an order is placed, paid, at a step; a cart is left; stock is low; a return is asked for).
- Step types on `automation:step_types` (refund an order, change stock, tag a customer, send an email of the store).
- `MishkaAutomation.signal/4` from a rule of the store, and ready workflows on `automation:templates`.
- A plugin step of the order flow is Commerce's own installer event; each step can start workflows.

## What is asked
- [ ] **"Ask a model" for an extension**: one call with a job name (`commerce.product_text`, `commerce.order_reply`, `commerce.segment_from_words`, `commerce.report_answer`), the values, the actor and the store; the answer is a draft. The store picks the model for a job in Automation's settings; Commerce never names a model.
- [ ] **One function that says whether Automation can be used for a store**, so the "Ask Automation" button shows or hides.

## The rule on every page
A person always accepts the draft; Commerce never lets a model change a record by itself. The run is in Activity and the notice comes from the notification centre.

## Done when
- [ ] The two asks are linked to their issues in mishka_automation.
- [ ] The job names of Commerce are listed in one module and in the docs.
