# A courier

Joins `commerce:shipping:carriers` with the contract `MishkaCommerce.Plugin.Carrier`.

A courier that says itself what a parcel costs, for each cart, and that makes the label of a parcel and tells where it is. A store that asks for it
(`MishkaCommerce.Delivery.key/1`) shows the prices beside its own rates, in the zones it delivers to.

## What you say of it

`key`, `label`, `summary`, and [what every plugin may say](README.md#what-every-plugin-says).

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `rates/1` | yes | What it offers for the cart, each a `MishkaCommerce.Plugin.Carrier.Offer`, none for a place it does not reach. |
| `state/1` | yes | Whether it can answer for the store now, or a sentence that says why not. It asks nobody. |
| `label/1` | no | Buys the label of a packed parcel. Asked again with the same `reference`, it answers the label it made. |
| `paper/1` | no | The file of a label it made, to print it again. |
| `scans/1` | no | What it heard of a parcel on the road, asked every few hours. |
| `page/1` | no | The page where the buyer follows a number. |
| `hear/2` | no | Is told that the store asks where a parcel is, or that something went wrong with it. |

A courier that calls you instead of being asked: prove the call is its own, then hand the scans to `MishkaCommerce.Delivery.Tracking.heard/5`. A scan that comes twice, late or
in another order changes nothing twice, by its `key`.

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-courier-with-prices-of-its-own). `MishkaCommerce.Test.CarrierCase` proves yours in one line.
