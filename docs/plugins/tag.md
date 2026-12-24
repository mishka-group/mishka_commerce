# A script on the pages of the shop

Joins `commerce:storefront:tags` with the contract `MishkaCommerce.Plugin.Tag`.

A plugin that tells another company of a visit, such as a tool that counts visitors or a network of ads.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `purpose:` | yes | What the visitor is asked about: `analytics` or `marketing`. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `script/1` | yes | What a page loads, nil for a page it does not follow. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-tag-of-another-company). `MishkaCommerce.Test.TagCase` proves yours in one line.
