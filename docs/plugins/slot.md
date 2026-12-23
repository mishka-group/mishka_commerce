# A part of a page

The contract is `MishkaCommerce.Slot`.

A part a plugin draws on a page of Commerce, at one of its places
(`MishkaCommerce.Events.places/0`): a card on an order, a column of the products, a section of the
settings.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `place:` | yes | The place it is drawn at. |
| `order:` | if you like | Where it sits among the parts of the place, low first. |
| `permissions:` | if you like | Who sees it: holding any of them is enough. |
| `component:` | if you like | The LiveComponent that draws it, given `id`, `part`, `record` and `context`. |
| `render:` | if you like | Or the function component that does. |
| `count:` | if you like | The number a tab shows, asked with the page's record. |
| `loads:` | if you like | What the page's read loads. |
| `handle:` | if you like | What a pressed action runs. |
| `area:` | if you like | The column of the page, for a place that leaves it open (`commerce:settings:sections`). |
| `icon:` | if you like | The icon of a button or a menu entry. |
| `tone:` | if you like | `:danger` for an action that destroys. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `shown?/1` | if you like | Whether it is drawn for this page's actor and store. Always, when not given. |

## An example, and its test

A whole one is in [places.md](../../usage-rules/places.md).
