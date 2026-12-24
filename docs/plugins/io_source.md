# A source of rows

Joins `commerce:io:sources` with the contract `MishkaCommerce.Plugin.IoSource`.

A plugin that brings rows from somewhere else than a file a person has, such as a warehouse system.

## What you say of it

`key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says).

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `fetch/2` | yes | The format and the pieces of a file with the rows, or a sentence. |
| `lists/0` | yes | The keys of the lists it brings rows for, such as `products`. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-source-of-rows). `MishkaCommerce.Test.IoSourceCase` proves yours in one line.
