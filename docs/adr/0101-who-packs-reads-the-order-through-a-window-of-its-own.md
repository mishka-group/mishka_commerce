# Who packs reads the order through a window of its own

A packer needs the name, the address and the pieces, and must see no price, no email and no phone (#44). The order has all of it, and its policies ask for the permission of
orders. A field policy for each price would have to be thought of again with every column the order gets.

So `Delivery.ToSend` is a second resource on the table of the orders, with the permission of deliveries. It has the few columns a packer needs, and what is not in it cannot be
read through it, whatever is added to the order later. It only reads: it has no migration (`migrate? false`) and no action that writes. The amounts that decide whether an order may be packed at
all are in it as private columns, which no page, filter or load reaches.

The same holds elsewhere on the way of a parcel:

- The parcel names its order by its number, and reads the address as it is asked (`goes_to`). The address is stored once, in the order, so a change of it needs no second write and an erased
  buyer leaves no copy.
- What the label cost is behind the permission for orders. So is the buyer's page, whose link is a key.
- An event, a webhook and telemetry name no person, no place and **no tracking number**: with it anybody opens the courier's page, which has the address (`Delivery.ParcelFacts`).
- The lanes ask the same expressions as the tabs of Orders (`OrderList.under/1`), so both show the same rows. A test compares them.
