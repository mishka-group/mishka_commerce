# A notice

The contract is `MishkaCommerce.Plugin.Notice`.

A plugin that hears a notice (`MishkaCommerce.Events.notices/0`, told with
`MishkaCommerce.PluginRun.tell/3`), after it happened and was committed.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `on:` | yes | The notice it hears. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `heard/2` | yes | Does what the plugin does with it. The answer is not read. |

## An example, and its test

A whole one is in [events.md](../../usage-rules/events.md#hear-a-notice).
