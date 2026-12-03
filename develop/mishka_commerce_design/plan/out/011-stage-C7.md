Stage C7: returns and refunds
---
Part of #1. Needs #9, #10. Pages: #46, #47. What every page shares: #3.

## Goal
A buyer sends something back and gets the money or store credit, in one flow.

## Steps
- [ ] Resources: `Return`, `ReturnLine` (reason, photos).
- [ ] The buyer asks for a return on their order page (a kit component), within the return rules of the store.
- [ ] One return: decide, how it comes back (label by email, bring it to the shop, keep it), receive, refund to the way they paid or as store credit; a refund makes a credit note.
- [ ] A full refund before shipping ends fulfilment.
- [ ] Events: `commerce:return:before_accept`, `commerce:return:received`, `commerce:refund:before_send`, `commerce:refund:sent`, `commerce:returns:reasons`.

## Done when
- [ ] A return is asked for by a buyer, accepted, received and refunded in the sandbox, and the stock comes back (truth test).
- [ ] A refund as store credit shows on the customer and is spent at the next checkout.
- [ ] A return outside the rules is refused with the reason in plain words.
