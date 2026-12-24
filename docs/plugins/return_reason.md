# A reason for a return

Joins `commerce:returns:reasons` with the contract `MishkaCommerce.Plugin.ReturnReason`.

A buyer who sends something back picks one reason. The store reads it beside the return and counts how often each was picked.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `buyer_text:` | if you like | What the buyer picks, when the store reads it in other words: "I changed my mind". |
| `icon:` | if you like | The icon beside it. |
| `tone:` | if you like | Its colour: `:ok`, `:warn`, `:bad`, `:info`, `:mute` or `:blue`. A store may give it another. |
| `faulty:` | if you like | The store was at fault: it is written off, the store pays the way back, and the first postage goes back too. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `refuse/2` | if you like | Why a line cannot come back for this reason, in a sentence the buyer reads, or nil. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-reason-to-send-something-back). `MishkaCommerce.Test.ReturnKindCase` proves yours in one line.
