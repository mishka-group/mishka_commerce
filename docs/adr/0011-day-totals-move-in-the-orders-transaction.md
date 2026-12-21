# The money numbers are day totals moved in the same transaction as the order

The same number must be the same on every page (#3, #13), and the issue says "aggregates kept by
AshOban jobs". A job alone would make the Overview lag behind Orders. So `Numbers.DayTotal` is moved
by atomic increments inside the transaction that places, pays, refunds or changes an order (an inline
signal), and every page reads money numbers only through `MishkaCommerce.Numbers`. The AshOban job
remains, nightly, to recompute and repair, and reports a drift as telemetry.

## Considered options

- Live aggregates over `Order` on every page. Refused: a card would be a scan, and each page would
  write its own definition of "sales".
- Job-only totals. Refused: numbers that disagree for a minute are the bug the plan forbids.
