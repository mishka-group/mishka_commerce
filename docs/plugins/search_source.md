# A search for the shop

Joins `commerce:storefront:search` with the contract `MishkaCommerce.Plugin.SearchSource`.

A plugin that searches the shop in place of Commerce, such as one with a search service of its own.

## What you say of it

`key`, `label`, `summary`, and [what every plugin may say](README.md#what-every-plugin-says).

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `search/2` | yes | The products with these words, the best first. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-search-of-your-own). `MishkaCommerce.Test.SearchSourceCase` proves yours in one line.
