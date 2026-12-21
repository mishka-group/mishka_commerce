# A product kind is a plugin that carries fulfilment, access and its end

Digital goods, vouchers and the like are "later, as a plugin" (#1), but a shop must stay one shop
when such a plugin is installed: one product list, one cart, one order, one customer, one refund. So
`commerce:product_edit:kinds` is more than an editor section. A `ProductKind` plugin answers
`fulfil/2`, `revoke/3`, `restore/2`, `buyer_parts/2`, `line_state/1`, `erase/2` and `export/2`, each
idempotent on the order line's id, and it never takes money, mails a receipt, makes a customer or
counts a sale itself. Commerce names no package that implements it; the test kit ships a small
stand-in and a contract case.

## Considered options

- Let such a package keep its own checkout and link the two by events. Refused: two carts, two
  receipts and two sets of numbers for one buyer.
- Build digital delivery into Commerce. Refused by the plan: Commerce stays small.
