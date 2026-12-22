# A merge moves everything, by a signal each area answers

A merge of two customers moves all there is, in one transaction, and is final. The design lets the seller
pick what moves; we do not: what is left behind would belong to a row nobody opens, and an order there is
lost to both. The seller picks who stays, which email and which name.

What moves is known by the areas that own it. Each resource with a `customer_id` listens to `:customer_merged`
of `MishkaCommerce.Buyers.Signals` with a `system_` action, and adds a line to `Buyers.Merge.moves/2`, which is
what the window says beforehand. The buyers' area names no order, return or cart. When one listener fails,
nothing has moved.

The other row stays, with `merged_into_id`, the email that was not kept, and no way to change it. An old link
opens the one who stayed, and a block of an email still finds the email of a merged row.
