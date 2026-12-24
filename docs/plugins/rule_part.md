# A part of an automatic rule

Joins `commerce:rules:parts` with the contract `MishkaCommerce.Plugin.RulePart`.

Something the "if" of a rule can look at, such as the weight of an order, or something its "then" can do, such as telling the kitchen.

## What you say of it

`key`, `label`, `summary`, [what every plugin may say](README.md#what-every-plugin-says), and:

| Option | What it is |
|---|---|
| `part:` | `:condition` for the "if", `:step` for the "then". |
| `about:` | What the rules it is for are about: `:order`, or `:product`. |
| `needs:` | The permission of the shop a person needs who puts it in a rule, beside the one of the orders or the products: `:customer` for a condition about the buyer. A step of an order needs `:order_move` when it says nothing. |
| `icon:` | The icon of the part: one of Commerce's, or a class of the core's icon library. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `asks/1` | yes | What a seller fills in: `kind` (`:number`, `:money`, `:text`, `:choice`, `:none`) with its `ops`, `choices`, `unit`, `min`, `max` and `decimals`. |
| `holds/3` | for a condition | The Ash expression that is true for an order, or a product, that fits. |
| `run/3` | for a step | Does it, and answers `:ok` or `{:error, sentence}`. The seller reads the sentence and can try the run again. |

A step runs in a job after what happened is saved. It may be asked once more for one run, so do a thing once by `about.run_id`. Give `about.context` to
every action of Commerce you call: then what you change starts no other rule.

## An example, and its test

Whole ones are in [kinds.md](../../usage-rules/kinds.md#a-part-of-a-rule). `MishkaCommerce.Test.RulePartCase` proves yours in one line.
