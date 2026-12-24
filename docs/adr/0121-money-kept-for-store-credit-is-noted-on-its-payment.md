# Money kept for store credit is noted on its payment

A buyer who takes store credit for a return leaves the money with the store. The payment does not know that: its provider says that all of it can still go back, and the order would let a second
person refund it too. The buyer would have both.

So the payment keeps `credited`, how much of it the store keeps for good, written under the lock of the payment in the transaction that gives the credit. `Pay.Figures.left/1` takes it off, and every
refund asks that, so no path has to remember it.

- What the order was paid with as store credit is given back first, and only then is credit given in place of money. So the sum of the credit lines of an order says how much of its own credit is still
  to be given, and a cancel (0008) counts right.
- A buyer who wants money gets store credit for the part they paid with it. There is no money of theirs for that.
- The amounts are decided under the lock of the order and kept on the return before a provider is asked. A press that is sent again, and the job, go on with the same ones.
- Refused: a refund in the ledger of the provider that never happens. It would need a provider's answer for money that does not move.
