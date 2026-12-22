# A hold is one row for a checkout, so it ends once

ADR 0006 had a hold row for each line. A sale, a cancel and the clock can then each end a part of it, and the job
of the clock beside a payment could give back half a checkout. A hold is one row for a cart with its lines beside it
(`Hold`, `HoldLine`). It ends by one compare and set on that row, in the transaction that moves the units, whatever
ends it.

- **Payment and clock at the same moment**: who changes the row first wins. When the clock won, `take/3` holds the
  units anew and says `Short` only when somebody else has the last one by then. A hold whose time is over and that
  the job did not reach is still the buyer's.
- **Who comes second at a place** locks that place alone and looks again. Locking every place of the variant, while a
  later one was held already, made two buyers wait for each other (found by the race test).
- A hold writes no stock move: nothing left the shelf. The line of a sale is written as it ships.

## Considered options

- One row a line, ended together in one transaction. Refused: two enders lock them in different orders.
- A lock on the variant for the whole checkout. Refused: every buyer of a hot product would wait for each payment page.
