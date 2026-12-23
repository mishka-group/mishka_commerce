# Texts to translate

Joins `commerce:languages:texts` with the contract `MishkaCommerce.Plugin.Texts`.

Something of a store that is written in each language, such as its products or
the emails it changed. The page Languages and currencies draws one bar for each, and lists what is
missing.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `order:` | if you like | Where its bar stands among the others, low first. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `counts/2` | yes | How many are written in each language, of how many. |
| `missing/3` | yes | What is not written yet in a language, `t:gap/0` each. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#texts-to-translate). `MishkaCommerce.Test.TextsCase` proves yours in one line.
