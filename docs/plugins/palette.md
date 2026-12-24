# Colours for a product without a photo

Joins `commerce:product_edit:palettes` with the contract `MishkaCommerce.Plugin.Palette`.

The colours of a store's tiles: what a product nobody gave a colour gets one of, and what a seller is offered beside the
colour control of the product editor.

## What you say of it

`key`, `label`, `summary`, and [what every plugin may say](README.md#what-every-plugin-says).

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `colors/1` | yes | The colours, each `#` and six digits. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#the-colours-of-the-tiles). `MishkaCommerce.Test.PaletteCase` proves yours in one line.
