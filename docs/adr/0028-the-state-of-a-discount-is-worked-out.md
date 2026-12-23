# The state of a discount is worked out, never kept

A row keeps what a person decided: `status` (draft, on, paused), the days, the limit. What it is now (`draft`,
`scheduled`, `on`, `off`, `idle`, `used_up`, `ended`) is the calculation `state`, in SQL, read by the list, the page, the
filter and the checkout alike. No job starts or ends a discount, so none can be late.

`idle` gives nothing, since every product and collection it was for is deleted, or its segment is. An empty scope means
everything, so a discount may never come to one by a deletion: the state asks the database what is still there.

Days are the store's. They are kept as days, and as the two moments they mean in the store's time zone, since a query
compares moments. The last day counts to its end.
