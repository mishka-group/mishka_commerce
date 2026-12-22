# The state of a discount is worked out, never kept

A row keeps what a person decided: `status` (draft, on, paused), the days, the limit. What it is now (`draft`,
`scheduled`, `on`, `paused`, `used_up`, `ended`) is the calculation `state`, in SQL, read by the list, the page, the
filter and the checkout alike. No job starts or ends a discount, so none can be late.

Days are the store's. They are kept as days, and as the two moments they mean in the store's time zone, since a query
compares moments. The last day counts to its end.
