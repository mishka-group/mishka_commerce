# Money: for an agent who touches an amount

Every amount is ex_money's `Money` of the type `MishkaCommerce.Amount` (`lib/mishka_commerce/amount.ex`), stored by ash_money
in the Postgres type `money_with_currency`. Decision: ADR 0050. Current. An area moves to it one at a time: until yours has, it
keeps `<name>_minor`, `currency` and `MishkaCommerce.Money` as they are, and one row never has both shapes.

## Which call

| For | Call |
|---|---|
| a column, an argument, a calculation | the type `MishkaCommerce.Amount`, and no other |
| a money field of a guarded_struct | `field :price, Money.t(), validator: {MishkaPay.Money, :field}`; `:signed_field` where it may be below zero, `:list_field` for a list |
| add, take away, multiply, nothing | `Money.add!/2`, `sub!/2`, `mult!/2`, `sum!/1`, `zero/1` |
| a percent; a discount over lines; a result with too many decimals | `Amount.percent/2`; `Amount.share/2`; `Amount.round/1` |
| one written in the code; the smallest there is; the sum of lines | `Amount.of("USD", "19.99")`; `Amount.least/1`; `Amount.sum/1` |
| which is more; the same; the dearest or the order of a list | `Amount.compare/2`; `Amount.same?/2`; `Enum.max(list, Amount)`, `Enum.sort_by(list, & &1.price, Amount)` |
| kept in JSON, as a rule keeps one, and read again | `Amount.kept/1`; `Amount.held/1` |
| a text for a person; the text of a box; what a person typed | `Amount.words/2`; `Amount.typed/1`; `Amount.read/3` |
| an amount for a file or another program | `Amount.plain/1` |

## The rules

1. **An amount carries its currency**, so a row that always has one needs no `currency` column. A check constraint says that the
   amounts of a row share it: `(paid).currency_code = (total).currency_code`.
2. **Never make one from text with `Money.new/2`**: it reads the text as the reader's language does, so in German `"1.250"` dinars
   are 1,250 and `"1.00"` is refused. `Amount.of/2` reads no language; `code_design_test.exs` refuses the other.
3. **In an expression write `a + -b`.** `a - b` is right in SQL and nothing in memory, with no error (ash_money 0.2.8).
   `code_design_test.exs` refuses it. A zero in the row's currency is `total + -total`; a whole number times money needs
   `type(count, :decimal)`.
4. **A filter, a sort or a sum over many rows works on the amount inside**: `price[:amount] < 30`, with an index on
   `((price).amount)`. The library's own operators serve no index and are 10 to 30 times slower. The other half is
   `price[:currency]`, not `:currency_code` as ash_money's usage rules say.
5. **A sum is of one currency.** Filter by `total[:currency]` first: a mixed one is a Postgres error, and in memory it is
   nothing. A sum of no rows is `nil`: the reader answers `Money.zero(currency)`.
6. **Round once per line, in Elixir**, with `Amount`. `price * 0.0825` in SQL is not rounded, and the type refuses to store it.
7. **Never `==`, `>`, `max/2`, `Enum.max/1` or a guard such as `when price > 0` on an amount.** Elixir compares the structs and
   raises nothing: a `Money` is above every number, and $9.00 is above $10.00. `code_design_test.exs` refuses it where a name
   tells that it is an amount, and every area has a test with amounts whose digits mislead (9.00 and 10.00, 10 and 10.00, two
   currencies). `Enum.max(list, Money)` is refused too: it is silent on two currencies, where `Amount` raises. And never
   one bare in a template or a text: `"#{money}"` writes HUF 1,250.50 as `HUF 1,250`.
8. **`min:` and `max:` hold what is sent**, not what `atomic_update/3` works out. A column that must not fall below zero has a check
   constraint on `(credit).amount`.
9. **An amount the shop charges is in the currency of its store**: `validate {OfStore, fields: [:price]}`
   (`store/__validations/of_store.ex`), with the check constraint of rule 1 for whatever writes past the action.

## Where it is wired

- `config :ash, known_types: [AshMoney.Types.Money]` lets Ash add and multiply money in memory. The suite says it in
  `config/config.exs`; inside the CMS `MishkaCommerce.Application.know_money/0` does as the app starts.
- The database type is a migration `mix ash.codegen` writes. Commerce declares it in `application/0` (`postgres_extensions`), and
  the CMS's repo reads that.
- No exchange rate is fetched: `config :ex_money, auto_start_exchange_rate_service: false`. `Store.Helpers.Rates` knows a rate.
- The tests of `Amount` read Arabic, German and Persian. Once for each clone, and again when Localize moves:
  `MIX_ENV=test mix localize.download_locales ar de fa`.
