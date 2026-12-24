# A way something comes back

Joins `commerce:returns:ways` with the contract `MishkaCommerce.Plugin.ReturnWay`.

A buyer picks how they send something back: with a label, to the shop, or as you add it. The store may choose another one before it says yes.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `icon:` | if you like | The icon beside it. |
| `buyer_text:` | if you like | What the buyer does, once the store said yes. |
| `comes_back:` | if you like | `false` when nothing travels, so the money can go at once. |
| `labelled:` | if you like | `true` when a parcel is sent, so its postage may be taken off the refund. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `offered?/1` | if you like | Whether the store offers it now. Always, when you leave it out. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-way-it-comes-back). `MishkaCommerce.Test.ReturnKindCase` proves yours in one line.
