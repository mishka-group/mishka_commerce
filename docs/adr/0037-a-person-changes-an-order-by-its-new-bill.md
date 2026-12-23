# A person changes an order by its new bill, and its money follows

ADR 0034 says an order is what was bought, whole. It stays so for everybody but one: a person who may make orders by hand (`order_place`)
can change what is in it, how it is sent and where, because a buyer who calls an hour later is better served by a change than by a
refund and a second order. This is what such a change is.

**It is priced once more, whole.** `Orders.Changing.bill/2` works out the lines, the delivery and the tax as they would be, writes nothing,
and says the difference. The page asks with that number. A line that stays keeps the price it was bought for. The country stays, as the
tax and the ways to send go by it.

**It is of the version the person saw.** Two people who change one order do not write over each other: the second is told that it changed.

**It ends when the order is packed.** Only the address may still be corrected then, while the delivery costs the same there. An order that
is a test, is disputed, went back in part or cost nothing is not changed either: a new order is clearer.

**Its money follows, outside the transaction.** Cheaper: the difference goes back at once through `Pay`. Dearer: the order waits as
part paid, and the buyer gets a page to pay the rest on (`Pay.checkout_order/3`). A provider can be down while the change is kept: the page
says what is still owed to whom, since "too much" and "missing" are counted from the payments and not remembered.

**So with cancelling.** `cancel_and_refund_order` gives the money back first and ends the order after it. One press has one id, so a press
sent twice pays once, and one that broke off in the middle goes on where it was. Store credit in a currency the store no longer has goes back
to nobody by itself: the order ends, and its history says that a person gives it by hand.
