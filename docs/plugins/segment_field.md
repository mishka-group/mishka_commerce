# A field for a segment of buyers

Joins `commerce:segments:fields` with the contract `MishkaCommerce.Plugin.SegmentField`.

Something a segment can look at, of a plugin's own, beside a customer's tags and what they said yes to: loyalty
points, a birthday, a membership.

## What you say of it

`key`, `label`, `summary`, and [what every plugin may say](README.md#what-every-plugin-says).

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `asks/1` | yes | What a seller fills in: `kind` (`:number`, `:money`, `:text`, `:choice`, `:none`) with its `ops`, `choices`, `unit`, `min`, `max` and `decimals`, as `MishkaCommerceWeb.FieldTypes.RuleRows` takes them. |
| `holds/3` | yes | The Ash expression that is true for who, or what, fits. A `:number` comes as an integer, or as a `Decimal` when `asks/1` has `decimals`. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-field-of-a-segment). `MishkaCommerce.Test.SegmentFieldCase` proves yours in one line.
