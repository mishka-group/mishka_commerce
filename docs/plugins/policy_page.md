# A policy page of the shop

Joins `commerce:storefront:policies` with the contract `MishkaCommerce.Plugin.PolicyPage`.

A plugin that brings a page of rules a shop needs, or a better text for one it has.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `slug:` | yes | The end of its address. |
| `links:` | if you like | Where the shop links to it: `footer`, `checkout`, `emails`. |
| `seller:` | if you like | Whether the page has to say who sells, by the legal name and the address. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `text/1` | yes | The text to start from, said with gettext in the language that is spoken. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-page-of-rules). `MishkaCommerce.Test.PolicyPageCase` proves yours in one line.
