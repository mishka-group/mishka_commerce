# Money is ex_money's `Money`, stored by ash_money

Replaces [0004](0004-money-is-integer-minor-units.md). The owner decided on 2026-12-23: money needs much care, we have no
time to write and keep our own sums, and mishka_pay already brings `ex_money`. So an amount is `ex_money`'s `%Money{}`
everywhere: in a row (`AshMoney.Types.Money`, the Postgres type `money_with_currency`), in a struct a plugin gets, in a
JSON answer (`{"amount": "19.90", "currency": "USD"}`), and at mishka_pay with no conversion. This also overrules "an
integer in minor units" of the plan (#1).

It moves area by area. Until an area has moved it keeps `<name>_minor` and `MishkaCommerce.Money`, and both are gone with
the last one. Nobody has installed Commerce, so no code reads the old shape and a database is made again.

## What we still write ourselves, and why

All of it is `MishkaCommerce.Amount`, so `Money` is always ex_money's.

- **One checked type**, a subtype of `AshMoney.Types.Money`. The library stores `10.555` yen as it is given. Ours refuses
  an unknown currency and more decimals than the currency has (ISO 4217: 0 for JPY, 2 for USD and HUF, 3 for KWD), and
  keeps exactly those places, so `5` and `5.00` dollars are one value. The check is mishka_pay's (`MishkaPay.Money`), and it
  comes before the library's own cast, which reads text as the reader's language does: `"1.250"` dinars
  in a German page would be 1,250.
- **Rounding is said once.** The library rounds half even by default. We round half up, once per line, as before:
  `Amount.round/1`, used by percent and by a converted price. It names the ISO places, and so does the spread: ex_money 6.6
  rounds to CLDR's by default, which has none for HUF, IDR and COP.
- **A spread amount** is `Money.spread/2`. Its parts add up to the whole, as ours did, but the odd cent can go to another
  line than before (the owner, 2026-12-23). Weights that are all zero are an error there; we split evenly. It is spread with the
  library's own rounding, half even; the parts add up to the whole with either.
- **Words for a person** go through one function, `Amount.words/2`: the core's `Localized.number/2`, as every number does,
  with `fractional_digits:` of the ISO places. Without it CLDR writes HUF, IRR and others with no decimals, and `currency_digits: :iso`
  gives way to a caller that asks for fewer. A `%Money{}` is never put into a template bare.
- **Reading what a person typed** stays ours (`TypedNumber`). `Money.parse/2` refuses `1234,5` and `1.234,56` for an
  English reader and cannot say "too many decimals".
- **A filter, a sort key or a sum over many rows uses the amount inside**: `price[:amount] < 30`, with an index on
  `((price).amount)`. The library's `<`, `+` and `sum` are PL/pgSQL functions that no index serves. Measured on one store
  of 100,000 rows: "under 30" 4 ms on integers, 130 ms with the operator, 8 ms through the amount; a sum 50 ms, 600 ms,
  80 ms. On a few rows (a customer's credit, a discount's month) the library's own `sum` is used.
- **A minus in an expression is written `a + -b`.** ash_money 0.2.8 answers nothing for `a - b` worked out in memory, with no
  error, though SQL is right. `test/mishka_commerce/code_design_test.exs` refuses it.
- **Check constraints** are SQL on `(total).amount` and `(total).currency_code`, and say that the amounts of one row have
  one currency.
- **No exchange rate service.** `config :ex_money, auto_start_exchange_rate_service: false`; a rate is the seller's or a
  plugin's, handed to `Money.to_currency/3`.

## What it costs, measured

An order row with eight amounts is about twice as large (27 MB against 60 MB for 200,000). Reading 100,000 orders into
structs takes 5 to 7 seconds against 1.5. Pages read 50 rows and exports stream, so we accept it. No amount stays an
integer.

## What it opens

`ash_double_entry` stores the same type with the same Postgres extension, so a ledger (#73) needs no second shape of
money. A unit price with more decimals than its currency is now a constraint of the type, not a new column.

## Considered options

- Stay on integers (0004). Refused by the owner: every sum, rounding and format would stay our code to keep right.
- `%Money{}` in Elixir over integer columns. Refused: two shapes, and AshMoney's type, operators and aggregates unused.
- `storage_type: :map` (jsonb). Refused: no operators, sums or sort in the database at all.
