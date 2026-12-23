# An order takes only money of its own kind, and gives what is somebody's only to who is named

[ADR 0007](0007-a-paid-checkout-becomes-an-order-by-one-upsert.md) says one cart gives one order. This says what that order may take.

**Test money pays a test order, real money a real one.** The mode of a provider can turn between an order and its next payment, so
it is asked in three places, each enough alone: `Pay.checkout_order/3` opens nothing with the other keys, `Orders.Placing` refuses
such a payment before it is settled, and `Orders.Counting` counts only money of the order's own kind. What is refused stays a payment
without an order and waits for a person. So real money that came for a test order is seen and can be given back.

**A typed email is no proof.** An order of a guest belongs to the customer of its email, and is counted for them: a code that is once
for each buyer, and a first order, are judged by it. What is somebody's own goes only to the customer the snapshot names by
`customer_id`, or the one they were merged into: their store credit, and a discount for one segment. `customer_id` is the customer
of the account that is signed in, or the one a person of the store picked, and never one that was looked up by a typed email.

A guest can still use up the "once for each buyer" of somebody whose email they type. The other way, codes without end for who types
a new address each time and gets the old one's count too, is worse, and the store can give the buyer another code.

**What was accepted is placed.** When a person accepts a payment whose discount is over or not the buyer's, the order is written at the
price that was paid. Its history says why no use was counted.

**An order that is cancelled gives its store credit back**, once, in the same transaction as its stock and its discounts, less what a
refund of it returned as credit. It holds none of the buyer's money by then: cancelling is refused until that is back.
