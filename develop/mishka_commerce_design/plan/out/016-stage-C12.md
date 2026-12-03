Stage C12: many stores and Mishka Cloud (stores, one store, plan and usage)
---
Part of #1. Needs #6. Pages: #61, #62, #63. What every page shares: #3.

## Goal
An agency runs many stores on one install, and a store can be a paid plan on Mishka Cloud.

## Steps
- [ ] Stores for a master: every store with its state, today's sales and what needs a look; the new-store wizard.
- [ ] One store: its set-up steps as a checklist that links to the page that holds each, its people, pause and open.
- [ ] Plan and usage: on Mishka Cloud the plan, its limits as meters and the bill; self-hosted shows no limits. Limits are asked from one module, so no page hard codes them.
- [ ] Events: `commerce:stores:columns`, `commerce:store:cards`, `commerce:plan:meters`.

## Done when
- [ ] A master makes a store with the wizard and a store admin of it sees only that store.
- [ ] A paused store takes no order and says so on its shop pages.
- [ ] On Cloud, a store at its product limit is told once, where it tries to add the next one.
