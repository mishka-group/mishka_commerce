Stage C8: buyers and offers (customers, segments, discounts, store credit, privacy)
---
Part of #1. Needs #8, #9. Pages: #48, #49, #50, #51, #52. What every page shares: #3.

## Goal
The shop knows its buyers and makes them offers.

## Steps
- [ ] Resources: `Customer` (tied to the CMS user), `Address`, `CustomerNote`, `Consent`, `Segment` with rules, `Discount`, `DiscountCode`, `DiscountUse`, `StoreCredit` (a ledger), `PrivacyRequest`.
- [ ] Customers as a table with saved views; one customer as a detail template with orders, notes, credit, tax number, "no tax", and the privacy card (send their data, erase).
- [ ] Merge two customers, with what moves over.
- [ ] Segments that fill themselves from rules, with a live count, used by discounts, emails and Automation.
- [ ] Discounts: a wizard with choice cards; codes or automatic; many codes at once; what can be used together; a chart of use against cost.
- [ ] Events: `commerce:customer:before_merge`, `commerce:customer:erased`, `commerce:segments:fields`, `commerce:discount:kinds`, `commerce:discount:before_apply`, `commerce:customers:groups`.

## Done when
- [ ] A segment "bought twice, nothing since 60 days" counts the right buyers and a discount for it works only for them.
- [ ] 500 single-use codes are made, exported, and each works once.
- [ ] An erase removes the name, email and addresses and keeps the orders for the books; it is in Activity without the erased values.
