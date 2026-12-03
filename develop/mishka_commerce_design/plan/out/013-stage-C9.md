Stage C9: numbers and money out (Overview, Live view, Reports, payouts)
---
Part of #1. Needs #9, #6. Pages: #23, #24, #25, #53. What every page shares: #3.

## Goal
The shop owner sees how the shop does, live and over time, and when the money reaches the bank.

## Steps
- [ ] The Overview: every card a `MishkaCmsCore.Dashboard.Widget`; arrange, hide and the card library through the customize mode of the CMS (needs #20).
- [ ] Aggregates kept by AshOban jobs so a card is one read; every number the same on every page that shows it.
- [ ] The Live view on PubSub: the map of the flow, the stream of what just happened, pause.
- [ ] Reports: ready reports as saved choices of what to count and how to split it, saved reports, a schedule that mails a file, reports of plugins.
- [ ] Payouts from the balance and payout calls of mishka_pay.
- [ ] Events: `commerce:overview:cards`, `commerce:overview:needs`, `commerce:live:events`, `commerce:reports:kinds`, `commerce:reports:splits`, `commerce:payouts:exports`.

## Done when
- [ ] The sales of today on the Overview, the Live view, Reports and Orders are the same number (one test reads all four).
- [ ] A card is added by a test plugin and can be hidden and moved by a user.
- [ ] A scheduled report arrives as a file by the store's own mail provider.
