# An order takes only money of its own kind, and gives what is somebody's only to who is named

[ADR 0007](0007-a-paid-checkout-becomes-an-order-by-one-upsert.md) says one cart gives one order. This says what that order may take.

**Test money pays a test order, real money a real one.** The mode of a provider can turn between an order and its next payment, so
it is asked in three places, each enough alone: `Pay.checkout_order/3` opens nothing with the other keys, `Orders.Placing` refuses
such a payment before it is settled, and `Orders.Counting` counts only money of the order's own kind. What is refused stays a payment
without an order and waits for a person. So real money that came for a test order is seen and can be given back.

**A typed email is no proof.** An order of a guest belongs to the customer of its email, so the store sees them as one. The order
says whether that customer was **named** or only typed (`named`), since nobody can tell afterwards. The buyer's own pages show the
named ones alone: the name and the address on another may be a stranger's. What is somebody's own goes only to the customer the snapshot names by
`customer_id`, or the one they were merged into: their store credit, and a discount for one segment. `customer_id` is the customer
of the account that is signed in, or the one a person of the store picked, and never one that was looked up by a typed email.

**Once for each buyer is counted for the two apart.** The use of a named customer counts against them, and that of a typed email against
who types it again. So a stranger uses up nothing of the person whose email they type. That one person can use a code once signed in
and once as a guest is the price of it, and who types a new email each time is stopped by no rule. A first order is still judged
by all orders of the customer, typed ones too: there the discount is for somebody the store never sold to.

**Whatever is off has its reason.** A snapshot with an amount off and no `discounts` is not built, nor is one whose discounts take off
something else, are for another cart or in another currency. So every discount is judged again and its use counted. A
discount a person of the store gives by hand has to become a part of `Offers.Applied`, not a hole in this rule.

**An order is in the currency its store sells in**, or it is refused.

**What was accepted is placed.** When a person accepts a payment whose discount is over or not the buyer's, the order is written at the
price that was paid. Its history says why no use was counted.

**An order that is cancelled gives its store credit back**, once, in the same transaction as its stock and its discounts, less what a
refund of it returned as credit. It holds none of the buyer's money by then: cancelling is refused until that is back.

**An order that is cancelled takes no money.** Cancelling ends the attempts of its cart in the same transaction, and whoever settles a
payment looks at the order under its lock. What a buyer pays a moment later is not the order's: the payment keeps the order it came
for (`late_order_id`), is counted nowhere, holds and frees nothing, and waits in "Needs you" to be given back. Nobody can accept
it. It is not sent back by itself, since money that leaves the store is a person's decision.
