# A word in the text of an email

Joins `commerce:emails:words` with the contract `MishkaCommerce.Plugin.EmailWord`.

A word in braces that a seller may write in the text of an email, filled for each buyer as it is sent.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `word:` | yes | What is written between the braces. `name`, `days` and `store` are Commerce's own. |
| `example:` | yes | What stands for it in the preview and in a test. |
| `emails:` | if you like | The keys of the emails it can be used in, all of them when left out. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `value/2` | yes | What it is for this buyer, in the language that is spoken. One that fails stops the email, which is tried again. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-word-in-the-text-of-an-email). `MishkaCommerce.Test.EmailWordCase` proves yours in one line.
