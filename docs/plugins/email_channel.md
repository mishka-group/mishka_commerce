# A way to write to a buyer

Joins `commerce:emails:channels` with the contract `MishkaCommerce.Plugin.EmailChannel`.

Another way the messages of a store go to its buyers, beside email: an SMS or a chat app. Each message is sent by a job of its own, so a
gateway that is down keeps no email back.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `icon:` | if you like | The icon of its row. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `takes?/2` | yes | Whether it carries this message. |
| `send/2` | yes | Sends it, and answers what the gateway calls it. It may be tried again: hand the gateway the `id` of the message. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#another-way-than-by-email). `MishkaCommerce.Test.EmailChannelCase` proves yours in one line.
