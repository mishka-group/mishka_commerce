# A payment settles only its own stored attempt, and is born with a notice

Every attempt to pay a cart is a row written before the provider is asked (`Pay.Checkout`), whose id is the
reference at the provider. An order is paid only when the row, the payment and the order agree, read again under one
lock. An attempt replaced by a newer one, or by a changed cart, never settles by itself. A payment is born with a
reason to look at it, which only an order takes away, and the database holds that.

This replaces two parts of the plan: the reference is the attempt's id, not `"<cart>:<attempt>"`, and a payment that
is not what was asked makes a notice with "accept" or "give back", not an order on hold.

Each attempt keeps its own frozen copy of what was being bought (`snapshot`). When a person accepts the payment of an
older attempt, the order is of exactly what that buyer paid for, though the cart is another one by now. When a thing in
it can no longer be sold, Accept says so and Give back stays.

The money is brought to its order by a job on our own row, tried until it is done. What hears the provider's message only
makes it faster. A cart becomes one order, and an order may have more than one payment: another attempt asks for what it
still owes, one at a time.

## Considered options

- `settles?(payment, amount)`, as it first was. Refused: a test payment, another store's or another cart's of the same
  amount passed.
- Place an order with a `hold_reason` for a payment that does not fit. Refused: it makes an order nobody asked for,
  and stock and numbers move for it.
- Clear the notice when a payment looks right, before the order is there. Refused: a crash between the two takes
  money that nobody is told of.
- Place the order in the hook on `mishka_pay:payment:changed`. Refused: it is stopped after 5 seconds, its answer is
  dropped and the message counts as done, so a paid order could wait for good.
- One snapshot on the cart. Refused: after a change of the cart, nobody knows any more what the first payment was for.
- Trust the provider to refuse a refund that is too large. Refused: a provider that settles by hand cannot, and two
  at once are decided by nobody.
