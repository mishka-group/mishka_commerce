# Sending the items again is an order for nothing

A parcel is lost and the buyer is to get the same things once more. The issue asks for one press with an undo (#45).

The press makes a new order through the door every order made by hand goes through: the pieces of the parcel at their price with a discount of all of it, the
same address, nothing to pay. So the stock is held as for any order, a packer finds it on Fulfilment, the tax is that of nothing, and the first order keeps its bill as it was. The two
name each other in their history, and the parcel keeps `resent_order_id`.

- The id of the new order is worked out from the parcel and the one sent before, so two presses make one order.
- Undo cancels the new order, as long as nothing of it left. After that it may be sent again anew.
- It is not for a parcel that is only late: the button stands on one that is lost or came back.

A second parcel of the same order was refused: the order would hold more pieces than were bought, and every sum over its lines would need to know it. A return (6.2) is where goods that came
back go on the shelf, or money goes back: a parcel that came back puts nothing on the shelf by itself, since somebody has to look at it first.
