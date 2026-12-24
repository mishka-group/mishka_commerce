# An order follows its parcels

An order may leave in several parcels (#44, #45), and its flow has the steps Packed, Shipped and Delivered. Two records that both say "it is on
its way" would soon say two things. So the parcel is what is true and the order follows it (`Delivery.Follow`): Packed once every piece is in a parcel, Shipped once
every parcel left, Delivered once the buyer has them all, and back when a parcel is opened again or taken back.

- **A person who presses on the order moves its parcels** (`Delivery.Bring`): "Mark as sent" hands over every parcel that waits, in the transaction of the
  order. There is no way to a step of the order that leaves its parcels behind.
- **The order is locked first**, then the parcel, then the stock. Two packers at once are one after the other, and the second reads that nothing is left to pack. The table has
  the sum of the pieces besides.
- **A parcel that is lost or came back did leave.** Its order stays Shipped, since what to do is a person's decision: send the items again, or give the money back. An
  opened parcel counts for nothing, and its number in the order is not used again.
- **An order on hold does not move and one that ended never does.** What a courier says of a parcel is kept all the same, and the order catches up as it is released. The packed
  parcels of an order that ends are opened by a job.
- **Plugins are asked before the transaction**, as for each step (`commerce:order:before_step`). What a courier tells has happened, so nobody is asked and nobody refuses it.

## The shelf

The pieces leave the shelf as the parcel does, in the same transaction, once: the parcel keeps `off_the_shelf` and the stock keeps one move for each parcel. The shelf never goes
below zero, so a person who hands over more than was counted is told to count first. A courier who has the parcel already cannot be told so: the parcel moves, says that
its pieces are still on the shelf, and a person settles it once the shelf is counted. We did not let the count go below zero for this: every reader of it would have to know why.

## Refused

- A state of the order with no parcel behind it, as it was before: nobody could say what the first of two parcels held, and the email of the second said nothing.
- A state "partly sent" of the order: how many parcels left is read from the parcels, and a step of the store's own flow is a row that a seller names (ADR 0035).
