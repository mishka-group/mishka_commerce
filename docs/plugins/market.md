# A source of exchange rates

Joins `commerce:languages:markets` with the contract `MishkaCommerce.Plugin.Market`.

A plugin of the Money card of Languages and currencies: one that knows
the rates of the day, one that has prices of its own for a country, or both.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `component:` | if you like | The LiveComponent it has in the Money card, given `id` and `context`. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `rates/2` | if you like | What one unit of `base` is in the currencies it knows. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#exchange-rates). `MishkaCommerce.Test.MarketCase` proves yours in one line.
