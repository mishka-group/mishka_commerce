# A step of the order flow

Joins `commerce:order:steps` with the contract `MishkaCommerce.Plugin.FlowStep`.

A step a plugin adds to the flow of a store's orders, such as Picked of a warehouse. It joins the flow after the step it
names, once its plugin is on, and leaves it with the plugin. The store may rename it, say who does it and how long it
may take, and not move or delete it.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `after:` | if you like | The key of the step it comes after: `paid`, `packed`, `shipped`, or another plugin's. |
| `who:` | if you like | Who does it: `warehouse`, `packing`, `support`, `courier`, `nobody` for what happens by itself, or a word of its own. |
| `target_hours:` | if you like | How long an order may wait for it, until the store says otherwise. 0 is no target. |
| `buyer_sees:` | if you like | Whether the buyer sees it where they follow their order, until the store says otherwise. |
| `icon:` | if you like | The icon on its card. |
| `reached_when:` | if you like | What brings an order to it, to end the sentence "Reached when: ...". The page leaves the line out without it. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `ready/2` | if you like | Whether this order may reach the step now. Always, when not given. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-step-orders-go-through). `MishkaCommerce.Test.FlowStepCase` proves yours in one line.
