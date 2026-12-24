# Custom fields and rules: a guide of the area

Read this before you change `lib/mishka_commerce/custom/`. Why it is so: ADR
[0065](../adr/0065-a-field-is-kept-in-its-record-and-copied-for-the-filters.md).

## Where things are

| What | Where |
|---|---|
| what a field is | `custom/field.ex`; what it must be before it is written `__changes/define.ex` |
| what a kind decides: asking, checking, saying | `custom/kinds.ex`; a plugin's `plugin/field_kind.ex` |
| what every form, page and file reads | `custom/fields.ex` |
| what a record needs to have fields | `__fragments/carries.ex`, and the statement of `__helpers/follow.ex` in its `postgres` |
| the copy a filter asks | `custom/field_value.ex` |
| the records of a shop's own kind | `custom/record_type.ex`, `custom/type_record.ex` |
| test verbs | `MishkaCommerce.Test.Custom`, `MishkaCommerce.Test.FieldKindCase` |

## The calls

| To | Call |
|---|---|
| know the fields of a record, or those at one place | `Fields.of(:product, site_id, :shop)` |
| save values | `MishkaCommerce.save_product_fields/3` and its four siblings, or `custom` in the save of a product, a variant or a collection |
| say what a record has | `Fields.shown(records, :product, :shop, site_id, language)`; for a visitor the calculation `shop_fields` |
| draw a field in a form | `Kinds.input/3` |

## What must stay true

1. **`custom` is what is true.** Nothing but the trigger writes `FieldValue`.
2. A value is checked by `Kinds.cast/3`, on the server, whoever sends it. What was in the record already is not checked again, so a
   choice that left the list stays.
3. A visitor reads `shop_fields`, never `custom`: that one is for the store's people.
4. A key and a kind never change. A name does.
5. A field is put away first and deleted for good later, by a job.
6. A field of a plugin that is off is in no form, and the values stay.

## Traps

- A save goes over the `custom` the row has now, under its lock (`__helpers/held.ex`), not over the one the page read.
- `custom` of an order also has what plugins gave as it was placed, names as given. `system_place` checks none of it.
- A new write of `custom` past Ash needs nothing: the trigger follows it.
