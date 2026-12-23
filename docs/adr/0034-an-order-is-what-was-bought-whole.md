# An order is what was bought, whole, and its money is counted again each time

**The snapshot holds everything an order ever says**: names, options, prices, the tax, the discounts as they were worked out, and the
delivery with its price, its days, its carrier, its zone and its pickup place. An order has one delivery choice, however many
parcels it goes in, and a parcel has no price of its own to the buyer. So there is no second truth about what the delivery cost.

A delivery that is not known to be settled builds no snapshot. The kinds are named, and an unknown one is refused, since a way that was
let through by mistake is paid for before anybody sees it.

**Its money is counted from its payments** (`Pay.figures/4`), never added up from messages, so one that comes twice, late or in another order
changes nothing.

**A test order counts nowhere.** It has a number of its own row (`KC-T0001`), takes no stock, discount or credit, and has no customer.

**Numbers are taken last in the transaction**, from the row of the store, so two at once wait for each other as shortly as can be, and
an order that fails leaves no gap.
