# A question

The contract is `MishkaCommerce.Plugin.Question`.

A plugin that answers a question Commerce asks before it does something
(`MishkaCommerce.Events.questions/0`, asked with `MishkaCommerce.PluginRun.ask/4`).

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `on:` | yes | The question it answers. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `ask/2` | yes | Lets it go on with the payload, or refuses with a sentence. |

## An example, and its test

A whole one is in [usage-rules.md](../../usage-rules.md) and [events.md](../../usage-rules/events.md#answer-a-question).
