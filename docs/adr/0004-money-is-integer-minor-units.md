# Money is integer minor units with a currency; ex_money only at the mishka_pay edge

Replaced by [0050](0050-money-is-ex-moneys-stored-by-ash-money.md) on 2026-12-23. Every area has moved, and `MishkaCommerce.Money` is gone.

The plan says an amount is an integer in minor units (#1). mishka_pay speaks ex_money's `%Money{}`
with a Decimal. We store `<name>_minor :integer` beside one `currency :string` per row, do every sum
on integers in `MishkaCommerce.Money`, and convert only where a call enters or leaves mishka_pay
(`MishkaPay.Money.from_minor/2`, `to_minor/1`). Rounding is half up once per line, and a spread
amount is allocated by largest remainder so parts add up to the whole.

## Considered options

- `AshMoney` or Decimal columns everywhere. Refused: grouped sums, atomic increments of the day
  totals and check constraints are simpler and exact on integers, and the plan fixed the shape.

  Asked again on 2026-12-22 for `ash_money` 0.2.8. It is good work and fits our `ex_money` 6, but it would put a
  second shape of money beside the integers, and a Postgres extension in the host's repo, for sums we already do.
  mishka_pay stays the one that takes and sends money. The question returns with a ledger: `ash_double_entry`
  is built on `ash_money`, and has a research issue of its own.
