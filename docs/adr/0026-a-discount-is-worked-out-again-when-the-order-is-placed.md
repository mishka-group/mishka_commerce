# A discount is worked out again when the order is placed

`Offers.price/3` answers what a cart costs and writes nothing. `Offers.take/3` runs inside the transaction of the
order. It holds the customer's row and the discounts' rows, judges every rule again, works the whole price out from
those rows and the order's own lines, and compares the two answers. When they differ the order is refused with a
sentence, and the buyer sees the new total before they buy.

We first compared the inputs (the same lines, the same rules) and missed one five times. Comparing the answer needs
no list of what may change. The price of it: a seller who changes a discount refuses the orders that are being placed at
that moment, once.

The locks sit after the cart, the payment attempts, the payment and the order: customer, discounts by id, code. The
stock's rows come after them. A plugin (`commerce:discount:before_apply`) is asked at the price alone, since nobody's
code runs while rows are held; its answer stands for that very cart and that very amount.
