# A payment settles only its own stored attempt, and is born with a notice

Every attempt to pay a cart is a row written before the provider is asked (`Pay.Checkout`), whose id is the
reference at the provider. An order is paid only when the row, the payment and the order agree, read again under one
lock. An attempt replaced by a newer one, or by a changed cart, never settles by itself. A payment is born with a
reason to look at it, which only an order takes away, and the database holds that.

This replaces two parts of the plan: the reference is the attempt's id, not `"<cart>:<attempt>"`, and a payment that
is not what was asked makes a notice with "accept" or "give back", not an order on hold.

## Considered options

- `settles?(payment, amount)`, as it first was. Refused: a test payment, another store's or another cart's of the same
  amount passed.
- Place an order with a `hold_reason` for a payment that does not fit. Refused: it makes an order nobody asked for,
  and stock and numbers move for it.
- Clear the notice when a payment looks right, before the order is there. Refused: a crash between the two takes
  money that nobody is told of.
