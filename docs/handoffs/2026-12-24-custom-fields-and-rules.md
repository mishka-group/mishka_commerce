# Custom fields and Rules (lane fields)

To work here, start with [the guide of the area](../agents/custom.md).

Issues #56 and #57, with the parts of #14 that belong to them.

## Done

- **A field** of nine kinds on products, variants, orders, customers and collections: in the editor and the forms, in filters, in the shop,
  in the export of products and in the words an email may use. A kind and a key stay as they are; a name, the choices and the places change.
- **A field is put away** and brought back with its values, and deleted for good only when asked again, by a job.
- **A type of record** with fields and records of its own, picked on a product through a field of the kind Record.
- **Filters and sorts at 100,000 products** ask the copy that a trigger keeps (ADR 0065, with the numbers).
- **A rule** is "when, if, then", tried out on what the store had, run once an event by a job after the transaction, stopped before a
  circle, seen run by run, told when it fails and tried again from the step that failed (ADR 0066).
- **Two places for plugins**: `Plugin.FieldKind` and `Plugin.RulePart`, each with an event, a case and an example.
- **Who reads what** is the record's own decision, for a filter and a sort as well. The table is in ADR 0065.
- The sample stores have fields with values, a type with records, and rules.

## Unlike the issues

- A field's record of the kind Company waits for companies, and a place "Checkout" for a cart that asks.
- Customers are filtered by a field through a segment, and the list of orders has no such filter yet.
- A rule offers only what something behind it can do. A task for support, "first in the list to pack", hiding cash on delivery and a line on the
  packing slip are not offered. A line in the history of the order is, and an email to the buyer once the emails give the step.
- A yes or no nobody answered counts as no in a filter and is empty on the page.

## Next

The lines of "Custom fields and rules" in [TODO.md](../../TODO.md).
