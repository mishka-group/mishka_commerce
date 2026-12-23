# A kind of discount

Joins `commerce:discount:kinds` with the contract `MishkaCommerce.Plugin.DiscountKind`.

A kind of discount of a plugin's own, beside percent, money off, buy some and get some, and free delivery.

## What you say of it

`key`, `label`, `summary`, and [what every plugin may say](README.md#what-every-plugin-says).

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `fields/0` | yes | The guarded_struct of what a seller fills in, or nil for nothing. |
| `take_off/3` | yes | What comes off each line, by the line's id, in the cart's currency. |
| `words/2` | yes | What it gives in a few words, for the seller's lists: "Third order 20% off". |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-kind-of-discount). `MishkaCommerce.Test.DiscountKindCase` proves yours in one line.
