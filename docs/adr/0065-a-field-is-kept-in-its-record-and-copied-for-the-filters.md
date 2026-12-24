# A custom field's value is kept in its record, and the database copies it for the filters

A record has the values of its custom fields in one map, `custom`, by the key of the field. That is what is true. A table,
`mishka_commerce_field_values`, has each value once more as words or as a number, with an index for each, and only a filter, a sort and a count
read it. A trigger on each of the five tables writes the copy, in the transaction of the write.

A map alone was the other choice. A filter over it reads every product, and an index for each field a seller makes would be a change of the
schema at run time. A table alone was the third: then a product cannot be read, copied or exported without a join, and an order could not
keep what its buyer wrote as they wrote it.

The trigger, and no change of Ash, since many actions write `custom`: a save, a copy, a merge of two customers, the order that is placed, an import.
One that forgets the copy would make a filter lie.

What follows: no code writes the table. A field that is archived keeps its values in both, so it comes back at once. A field deleted for good is
taken out of the maps by a job, some hundred at a time.

## Who may read what

The first cut let whoever keeps the fields (Extend) read the copy, and with it the values of customers and orders. A copy has the rights
of what it is copied from, so no permission reads it now: a row is reached through a record the reader may read, and its `words` and
`number` not even there.

| What | Who reads it |
|---|---|
| the fields, the record types and their records | `extend`; a visitor what a field of the shop picked |
| a value of a product, a variant or a collection | `catalogue`; a visitor a field that is placed on the shop |
| a value of an order | `order` |
| a value of a customer | `customer` |
| a row of the copy | nobody; an expression of ours and a count, as the system |
| the file of an export | `catalogue` |

A filter that came from outside finds a value out as surely as reading it, so it takes a field only when this reader may see it.

## How fast

100,000 products, each with three fields, PostgreSQL 18 on a laptop that was busy (load 30):

| Asked | Took |
|---|---|
| 25 products by a choice that a quarter has, or that few have | 3 to 5 ms |
| 25 products by a number | 3 to 11 ms |
| 25 products in the order of a number | 4 to 16 ms |
| the count of a quarter, 25,000 | 107 to 139 ms |
| how many have a value, for three fields | 184 ms |
| the same choice asked of the map, with no copy | 49 to 79 ms |
| 100,000 products written, with the trigger | 37 s |
