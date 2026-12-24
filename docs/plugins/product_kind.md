# A kind of product

Joins `commerce:product_edit:kinds` with the contract `MishkaCommerce.Plugin.ProductKind`.

A kind of product: what a line of it is once it is paid (ADR 0013). `physical` is built in, with stock,
a weight and a parcel. A plugin adds another: a service that is booked, a voucher, or goods another
package hands out, such as a file, a licence key or access to something, that ends when the money
goes back.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `icon:` | if you like | The icon of its products until a seller picks another: one of Commerce's, `gift`, or a class of the core's icon library. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `buyer_parts/2` | yes | What the buyer got, for their order's page and its mail. Nothing before it is fulfilled. |
| `can_sell/2` | yes | Whether so many may be sold now, else a sentence for the buyer. |
| `editor_section/1` | yes | The guarded_struct of what it keeps for a product or a variant, or nil for nothing. |
| `erase/2` | yes | Forgets who the buyer is. What the books need stays, without a name. |
| `export/2` | yes | What it keeps about the buyer, for the buyer. |
| `fulfil/2` | yes | Hands the paid line out and answers its own reference. A hold waits for the store with a sentence; an error is tried again. |
| `line_state/1` | yes | How the line stands, for the store's own order page. |
| `needs_delivery?/1` | yes | Whether it goes in a parcel. A cart of only such that do not asks no address and no rate. |
| `numbers/2` | if you like | Counts for a report, by a word each: how many were handed out. |
| `restore/2` | yes | Gives taken units back. |
| `revoke/3` | yes | Takes so many units back, and what was handed out for them. |
| `tracks_stock?/1` | yes | Whether the store counts its units. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-kind-of-product). `MishkaCommerce.Test.ProductKindCase` proves yours in one line.
