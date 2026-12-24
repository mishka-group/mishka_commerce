# A way to pay

Joins `commerce:provider:methods` with the contract `MishkaCommerce.Plugin.PayWay`.

A way to pay a provider brings: a card, PayPal, cash on delivery. It gives the words, the icon and what the
checkout asks the provider for, and never holds a provider's code: that is a `MishkaPay.Provider` of
mishka_pay.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `provider:` | yes | The id of the provider at mishka_pay. |
| `method:` | if you like | The provider's own name of the way. Without it the provider's page offers what it has. |
| `icon:` | if you like | The icon beside its name. The first way of a provider gives the provider its own. |
| `tone:` | if you like | The colour behind the icon. |
| `image:` | if you like | The address of a picture, such as the provider's mark. It is drawn instead of the icon. |
| `by_hand:` | if you like | Whether a person of the store marks it paid: the order waits for the money. |
| `buyer_text:` | if you like | What the buyer is told, until the store writes its own. |
| `held_label:` | if you like | What the seller reads when they hold the money of an order they make. The label, when not given. |
| `keys:` | if you like | The guarded_struct of the provider's keys, when it asks for more than `MishkaCommerce.Pay.Keys` has. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `fits?/2` | if you like | Whether it can pay this sale, `%{total: Money, delivery: map \| nil}`: a limit for cash, a country. Always, when not given. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-way-to-pay). `MishkaCommerce.Test.PayWayCase` proves yours in one line.
