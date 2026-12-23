# A rule for a collection

Joins `commerce:collections:rules` with the contract `MishkaCommerce.Plugin.CollectionRule`.

Something the rule of a collection can look at, of a plugin's own, beside a product's price, options, words, type and
stock: the stars of its reviews, a season, a supplier.

## What you say of it

`key`, `label`, `summary`, and [what every plugin may say](README.md#what-every-plugin-says).

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `asks/1` | yes | What a seller fills in: `kind` (`:number`, `:money`, `:text`, `:choice`, `:none`) with its `ops`, `choices`, `unit`, `min`, `max` and `decimals`, as `MishkaCommerceWeb.FieldTypes.RuleRows` takes them. |
| `holds/3` | yes | The Ash expression that is true for who, or what, fits. A `:number` comes as an integer, or as a `Decimal` when `asks/1` has `decimals`. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-rule-of-a-collection). `MishkaCommerce.Test.CollectionRuleCase` proves yours in one line.
