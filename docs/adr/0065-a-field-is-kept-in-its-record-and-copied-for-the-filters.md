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
