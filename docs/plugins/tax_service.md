# A tax service

Joins `commerce:tax:services` with the contract `MishkaCommerce.Plugin.TaxService`.

What works the tax of a cart out. Commerce ships one, the tax service of the store's payment provider
(`MishkaCommerce.Pay.TaxServices.OfProvider`); a plugin brings another.

## What you say of it

`key`, `label`, `summary`, and [what every plugin may say](README.md#what-every-plugin-says).

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `basis/1` | if you like | Everything it counts with now beside the cart: the account, its keys, the places. A kept answer is asked again when it changes. A service whose rates can change gives it. |
| `calculate/1` | yes | The tax of each line. |
| `record/2` | yes | Writes a paid sale in the service's own reports. |
| `state/1` | yes | Whether it can count for the store now, or a sentence that says why not. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-tax-service). `MishkaCommerce.Test.TaxServiceCase` proves yours in one line.
