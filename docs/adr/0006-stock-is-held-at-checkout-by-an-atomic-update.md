# The last unit: held only at checkout, by an atomic update under a database check

Two buyers must never both get the last unit (#5), and a cart must not lock stock while a visitor
browses (#8). A hold is taken when a checkout starts: one transaction writes `Hold` rows and, for
each line in the order of `variant_id`, one atomic update `held = held + q` whose filter is
`on_shelf - held >= q`, with the check constraint `held <= on_shelf` behind it. The loser gets a
plain sentence. A hold expires by an AshOban trigger; placing the order turns it into `taken`.

## Considered options

- `SELECT ... FOR UPDATE` in a change, then write. Refused: read-then-write in code, where one
  statement and a constraint do it.
- Hold at "add to cart". Refused by the plan, and it lets a bot empty a shelf.
- No hold, check at payment. Refused: the buyer would pay for what is gone.
