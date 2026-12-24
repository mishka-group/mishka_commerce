# An email the store sends

Joins `commerce:emails:kinds` with the contract `MishkaCommerce.Plugin.Email`.

An email beside those of Commerce. The seller finds it on the page Emails, switches it, changes its words, tries it and sees what was
sent, as every other. Whoever knows the moment has it sent with `MishkaCommerce.Mail.post/3`, once for each `once`.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `icon:` | if you like | The icon of its row. |
| `group:` | if you like | The heading it stands under: `orders`, `money`, `returns`, `carts`, `buyers` or `other`. |
| `order:` | if you like | Where it stands in its group, low first. |
| `button:` | if you like | What its button says, in English. |
| `needed:` | if you like | Whether the seller is asked once more before it is switched off. |
| `advert:` | if you like | Whether the buyer did not need it. It goes only to a customer who said yes to emails. |
| `items:` | if you like | Whether the items and the total of its order stand in it. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `words/0` | yes | Its heading and text in English, with `{name}` where the name of the buyer goes. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#an-email-of-your-own). `MishkaCommerce.Test.EmailCase` proves yours in one line.
