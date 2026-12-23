# A courier

Joins `commerce:shipping:carriers` with the contract `MishkaCommerce.Plugin.Carrier`.

A courier that says itself what a parcel costs, for each cart. A store that asks for it
(`MishkaCommerce.Delivery.key/1`) shows the answers beside its own rates, in the zones it delivers to.

## What you say of it

`key`, `label`, `summary`, and [what every plugin may say](README.md#what-every-plugin-says).

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `rates/1` | yes | What it offers for the cart, each a `MishkaCommerce.Plugin.Carrier.Offer`, none for a place it does not reach. |
| `state/1` | yes | Whether it can answer for the store now, or a sentence that says why not. It asks nobody. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-courier-with-prices-of-its-own). `MishkaCommerce.Test.CarrierCase` proves yours in one line.
