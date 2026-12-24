# A kind of custom field

Joins `commerce:fields:kinds` with the contract `MishkaCommerce.Plugin.FieldKind`.

A kind beside text, a number, a date and the others: a colour, a point on a map, a licence class. A seller picks it as they add a field on the page
Custom fields, and it is then in the forms, the shop, the export and the API as any other.

## What you say of it

`key`, `label`, `summary`, [what every plugin may say](README.md#what-every-plugin-says), and:

| Option | What it is |
|---|---|
| `icon:` | The icon of the kind: one of Commerce's, or a class of the core's icon library. |
| `sorts_as:` | How the database puts its values in order: `:text` by letter, or `:number`. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `input/2` | yes | How a form asks for it: `as` (`:text`, `:number`, `:switch`, `:date` or `:choice`), with `placeholder`, `help`, `max` and `choices`. |
| `cast/3` | yes | The value as the record keeps it, a text, a whole number, `true` or `false`; or what is wrong, to end a sentence that starts with the name of the field. |
| `said/3` | yes | The value as a person reads it. It is drawn as text, never as HTML. |

With the plugin off its fields leave every form, page and filter, and the records keep their values.

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-kind-of-custom-field). `MishkaCommerce.Test.FieldKindCase` proves yours in one line.
