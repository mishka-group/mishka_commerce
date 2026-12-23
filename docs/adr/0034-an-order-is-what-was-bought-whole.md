# An order is what was bought, whole, and its money is counted again each time

**The snapshot holds everything an order ever says**: names, options, prices, the tax, the discounts as they were worked out, and the
delivery with its price, its days, its carrier, its zone and its pickup place. An order has one delivery choice, however many
parcels it goes in, and a parcel has no price of its own to the buyer. So there is no second truth about what the delivery cost.

A delivery that is not known to be settled builds no snapshot. The kinds are named, and an unknown one is refused, since a way that was
let through by mistake is paid for before anybody sees it. No delivery at all is one too, unless every line says that it is not
`delivered`. A line that says nothing has to be sent.

**Its money is counted from its payments** (`Pay.figures/4`), never added up from messages, so one that comes twice, late or in another order
changes nothing.

**A part of the money lets nothing go.** The step Paid starts what cannot be taken back: a workflow, a parcel. So an order of which less came
than it costs stays where it is and says what is missing. A person who may work on payments can let it go on, and the history says who, why
and how much was missing. What is held on a card counts for this as money that is there. Once a parcel left, what became of the
money since does not keep it from being delivered.

**A test order counts nowhere.** It has a number of its own row (`KC-T0001`), takes no stock, discount or credit, and has no customer.

**Numbers are taken last in the transaction**, from the row of the store, so two at once wait for each other as shortly as can be, and
an order that fails leaves no gap.
