# Something that waits for a person

Joins `commerce:overview:needs` with the contract `MishkaCommerce.Plugin.Need`.

A line under "Needs you" on the Overview. The bell of the top bar shows the same line, on every page of the admin. It says what
waits, how many of it, and leads to the page that settles it.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `permissions:` | if you like | Who it is asked for: holding any of them is enough. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `lines/1` | yes | What waits for the person, as `MishkaCommerce.Numbers.Need` takes it. |

A line with a `count` of 0 is not shown. The list is read each time an admin page opens, so make it one grouped read.

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#something-that-waits). `MishkaCommerce.Test.NeedCase` proves yours in one line.
