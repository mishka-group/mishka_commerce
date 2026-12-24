# Custom fields and rules: a guide of the area

Read this before you change `lib/mishka_commerce/custom/`. Why it is so: ADR
[0065](../adr/0065-a-field-is-kept-in-its-record-and-copied-for-the-filters.md) for the fields,
[0067](../adr/0067-a-rule-is-parts-by-name-and-a-run-is-a-row.md) for the rules.

## Where things are

| What | Where |
|---|---|
| what a field is | `custom/field.ex`; what it must be before it is written `__changes/define.ex` |
| what a kind decides: asking, checking, saying | `custom/kinds.ex`; a plugin's `plugin/field_kind.ex` |
| what every form, page and file reads | `custom/fields.ex` |
| what a record needs to have fields | `__fragments/carries.ex`, and the statement of `__helpers/follow.ex` in its `postgres` |
| the copy a filter asks | `custom/field_value.ex` |
| the records of a shop's own kind | `custom/record_type.ex`, `custom/type_record.ex` |
| the page Custom fields | `live/admin/dashboard/fields/`, its words and cells in `parts/custom/` |
| what a rule is, and when it runs | `custom/rule.ex`, `custom/moments.ex` |
| what it can ask, and what it can do | `custom/order_fields.ex`, `custom/product_fields.ex`, `custom/steps.ex`; a plugin's `plugin/rule_part.ex`; all of them by `custom/rule_parts.ex` |
| a run of it | `custom/rule_run.ex`, `__changes/perform.ex`; what opens it and what tries a rule out `custom/rules.ex` |
| the page Rules | `live/admin/dashboard/rules/`; the switches of other pages `custom/built_in.ex`; the templates `custom/rule_templates.ex` |
| test verbs | `MishkaCommerce.Test.Custom`, `MishkaCommerce.Test.FieldKindCase` |

## The calls

| To | Call |
|---|---|
| know the fields of a record, or those at one place | `Fields.of(:product, site_id, :shop)` |
| save values | `MishkaCommerce.save_product_fields/3` and its four siblings, or `custom` in the save of a product, a variant or a collection |
| say what a record has | `Fields.shown(records, :product, :shop, site_id, language)`; for a visitor the calculation `shop_fields` |
| draw a field in a form | `Kinds.input/3` |
| know what a rule would do | `Rules.try_out(rule, tenant: site_id, actor: actor)` |
| have an event start rules | a line in `Moments`, and in `Extend.Outward` |

## What must stay true

1. **`custom` is what is true.** Nothing but the trigger writes `FieldValue`.
2. A value is checked by `Kinds.cast/3`, on the server, whoever sends it. What was in the record already is not checked again, so a
   choice that left the list stays.
3. A visitor reads `shop_fields`, never `custom`: that one is for the store's people.
4. A key and a kind never change. A name does.
5. A field is put away first and deleted for good later, by a job.
6. A field of a plugin that is off is in no form, and the values stay.

7. Nobody reads `FieldValue` by a permission. A filter that comes from outside takes a field only when its reader may see it.
8. A step changes a record with `Steps.context/1`, or what follows from it starts another rule.
9. A part that looks at a buyer or changes an order names the permission it `needs`. Who makes the rule must hold it.

## Traps

- A save goes over the `custom` the row has now, under its lock (`__helpers/held.ex`), not over the one the page read.
- `custom` of an order also has what plugins gave as it was placed, names as given. `system_place` checks none of it.
- A step is asked twice when a server stops in the middle of it. Do it so that twice is once.
- An attribute with `filterable? false` is refused in an expression of ours as well: give it a calculation, as `is_tagged`.
- A new write of `custom` past Ash needs nothing: the trigger follows it.

## What a visitor reads

`custom` is behind a field policy on each of the five resources: a visitor, and a buyer on their own order and profile, gets an
`Ash.ForbiddenField`. A page loads `on_shop` with the record: the database keeps only the values whose field has the place
`shop`, so the row that a block holds never has the rest. The API gives `shop_fields`. A new door for visitors gets its line in
`test/mishka_commerce/custom/field_privacy_test.exs`.
