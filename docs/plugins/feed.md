# A product feed

Joins `commerce:storefront:feeds` with the contract `MishkaCommerce.Plugin.Feed`.

A plugin that writes a feed: a file of the products of the shop another service reads by its address.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `extension:` | yes | Of the file, such as `xml`. |
| `content_type:` | yes | The file is always UTF-8. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `close/1` | if you like | What comes last. |
| `entry/1` | yes | A variant as the feed writes it, or why it is left out. |
| `open/1` | if you like | What comes first. `store` is `%{name:, url:, language:, currency:}`. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-product-feed). `MishkaCommerce.Test.FeedCase` proves yours in one line.
