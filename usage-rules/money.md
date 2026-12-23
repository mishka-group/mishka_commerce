# Money

An amount is a `Money` of [ex_money](https://hexdocs.pm/ex_money): a `Decimal` and its currency, never a float.
`MishkaCommerce.Amount` is the type of an attribute that holds one, and has what a shop adds: rounding, sharing and writing.

**Not every contract hands it yet.** A field named `<name>_minor` is still a whole number of the currency's smallest unit, with
the currency beside it, and [kinds.md](kinds.md) and [events.md](events.md) say so of each. Those fields change to `Money` one
area at a time before the first release.

## An attribute of yours

```elixir
attribute :wrapping, MishkaCommerce.Amount, public?: true, constraints: [min: 0]
```

It takes a `Money`, or a map as JSON gives it: `%{"amount" => "19.90", "currency" => "USD"}`. It refuses an unknown currency, a float,
and more decimals than the currency has: none for JPY, two for USD, three for KWD. JSON gives the same map back, the amount as
text.

## Sums

```elixir
price = Money.new(:USD, Decimal.new("19.99"))
three = Money.mult!(price, 3)
tax = Amount.percent(three, "8.25")
total = Money.add!(three, tax)
```

- Add, take away, multiply and compare with `Money`'s own functions. **Two currencies are never added**: it raises. Compare with
  `Money.compare!/2` or `Amount.same?/2`, never with `==`, `<` or `max/2`: Elixir compares the structs, says that $9.00 is more
  than $10.00, and raises nothing. The dearest of a list is `Enum.max(prices, Amount)`.
- **An amount your code writes as text is `Amount.of("USD", "19.99")`**, not `Money.new/2`, which reads text as the reader's
  language does: in German `"1.250"` is 1,250.
- **Round once per line**, half up, with `Amount.round/1`. `Amount.percent/2` has done it.
- **Share a discount with `Amount.share/2`.** The parts always add up to the whole. Do not count on which line gets the odd cent.

```elixir
[mug, bowl] = Amount.share(Money.new(:USD, 5), [Money.new(:USD, 30), Money.new(:USD, 10)])
```

- In an Ash expression write `total + -paid`, not `total - paid`: the second is nothing when Ash works it out in memory.

## For a person

```elixir
Amount.words(total)
```

It is in the reader's language, with every decimal that is charged. Never put a `Money` into a template or a text as it is. What a
person typed is read with `Amount.read/3`, which answers `{:ok, money}` or why it cannot be read.
