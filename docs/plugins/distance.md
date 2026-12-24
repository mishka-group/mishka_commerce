# A way to measure a distance

Joins `commerce:shipping:distances` with the contract `MishkaCommerce.Plugin.Distance`.

How far a buyer is from the shop, for a store whose own delivery goes by a distance. Commerce looks no address up on a
map, so without a plugin of this kind such a delivery is offered to nobody, and the Shipping page says so.

## What you say of it

`key`, `label`, `summary`, and [what every plugin may say](README.md#what-every-plugin-says).

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `distance/2` | yes | How far the address of the request is from its `ship_from`, in the unit asked for, or `:unknown`. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#how-far-a-buyer-is).
