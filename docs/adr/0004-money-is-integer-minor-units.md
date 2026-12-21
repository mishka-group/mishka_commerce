# Money is integer minor units with a currency; ex_money only at the mishka_pay edge

The plan says an amount is an integer in minor units (#1). mishka_pay speaks ex_money's `%Money{}`
with a Decimal. We store `<name>_minor :integer` beside one `currency :string` per row, do every sum
on integers in `MishkaCommerce.Money`, and convert only where a call enters or leaves mishka_pay
(`MishkaPay.Money.from_minor/2`, `to_minor/1`). Rounding is half up once per line, and a spread
amount is allocated by largest remainder so parts add up to the whole.

## Considered options

- `AshMoney` or Decimal columns everywhere. Refused: grouped sums, atomic increments of the day
  totals and check constraints are simpler and exact on integers, and the plan fixed the shape.
