# What is in a collection is asked each time, and never kept

A collection by rule has no rows of members. Its rules, a list of one shape in the collection itself, become an Ash expression over
`Product` (`Collections.holding/1`), and the page, the counts, the filter of Products and the lines of a cart put that same
expression into their own query. So a product is in the moment its price changes, and no job, notifier or sweep can be late or
missed. Each collection and each rule is counted by a query of its own, in no order and up to 1,000, after the page is drawn: one
query of conditional sums for all of them was slower, since it had to look at every product. What a rule asks of a product may be
kept on the product ([0036](0036-a-product-keeps-whether-it-is-sold-out-and-its-least-price.md)). Measured with 100,000 products:
see `docs/handoffs/2026-12-23-collections-fast.md`.

The other way was a table of members kept by a job, as `SegmentMember` is. A segment needs one because joining and leaving is
told; nobody is told that a product joined a collection. When somebody must be, or a store outgrows this, a table can come
behind the same functions.

A rule nobody understands, such as one of a plugin that is off, fits no product and is never skipped: a collection that lost a
rule would show more than its keeper meant.

Only a collection by hand has rows (`CollectionItem`), with a place each. Its address stays when it is renamed, and a deleted one
can be brought back with its products, since links on the site and discounts point at it. A discount for a deleted collection fits
nothing, which is safer than everything.
