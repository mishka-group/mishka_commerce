# A kind of delivery rate

Joins `commerce:shipping:rates` with the contract `MishkaCommerce.Plugin.Rate`.

A way of a plugin's own to work the price of a delivery out, beside one price and a price by the cart. The seller
picks it for a rate of a zone, and names the rate and says how long it takes as for any other.

## What you say of it

`key`, `label`, `summary`, and [what every plugin may say](README.md#what-every-plugin-says).

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `fields/0` | yes | The guarded_struct of what a seller fills in, or nil for nothing. |
| `price/2` | yes | What the delivery of this cart costs the buyer, in the currency of the request. |
| `words/2` | yes | The price in a few words, for the seller's lists: "$2.00 for each item". |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-price-for-the-delivery). `MishkaCommerce.Test.RateCase` proves yours in one line.
