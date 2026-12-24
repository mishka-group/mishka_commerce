# A block for the pages of the shop

Joins `commerce:storefront:blocks` with the contract `MishkaCommerce.Plugin.Block`.

A plugin that brings a block of its own to the page builder, such as a size guide or the stars of a review.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `component:` | yes | The name of the component, with a prefix of the plugin's own. |
| `icon:` | if you like | Its icon on the page Storefront. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `source/0` | yes | The component: `template`, and `attrs`, `slots`, `helpers` and `visitor` when it has them. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-block-for-the-page-builder). `MishkaCommerce.Test.BlockCase` proves yours in one line.
