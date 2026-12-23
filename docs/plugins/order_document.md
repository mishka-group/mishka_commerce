# A paper of an order

Joins `commerce:order:documents` with the contract `MishkaCommerce.Plugin.OrderDocument`.

A paper of an order a plugin makes, such as an invoice or a customs form. It stands in "Documents" on the page of the order, beside the
packing slip of the core.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `icon:` | if you like |  |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `of/2` | yes | The papers of this order that are there, each with a `title`, a `path` and maybe a `note`. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-paper-of-an-order). `MishkaCommerce.Test.OrderDocumentCase` proves yours in one line.
