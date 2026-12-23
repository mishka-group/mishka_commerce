# One call says what a cart may choose, and a price nobody gave is no price

`MishkaCommerce.Delivery.offers/2` answers the checkout, the cart and "Try a cart" alike, so a seller sees what a buyer sees. When the
order is placed the picked offer is worked out again (`choose/3`), never taken from the browser.

**Only a settled price can be chosen, and only the one the buyer saw.** `choose/3` refuses an estimate and an offer that waits for a
postcode or a distance. A price that is another one by then, higher or lower, comes back as a change with both prices, and a
courier that did not answer that time asks the buyer to press again: neither is taken silently, and neither makes the offer vanish.
Whoever pays for the change is a buyer who said yes to it.

What a plugin or a courier does not answer in time, or answers wrongly, is left out with its reason. No last price, no guess and
no zero stands in for it.

**A product with no weight has no price by weight.** The weight of a cart is known or not known: one physical item without one makes
it not known, however much the others weigh. Then a rate with an amount for each kilogram is left out, except for a cart that is
over the rate's "free from", since that price does not go by the weight; no courier is asked; a plugin's rate is asked, with no
weight and the count of such items, and answers `:none` if it needs one. A flat rate, a rate by the cart, pickup and local delivery
stay. The seller reads which products lack a weight on Shipping, on the zone, in "Try a cart" and in `ready/1`. The other ways were
worse: to count it as nothing sells every heavy parcel at the first kilogram, a weight for all products is a guess the seller never
made, and to refuse the cart stops a store whose prices do not go by weight at all.

**The most a price may be goes by what the currency is worth**, in steps of ten (`MishkaCommerce.Helpers.Worth`), since one number is
too much for a dinar and nothing for a rial. It is there to catch a slip of the hand, so it need not be exact.

**A plugin is never asked inside a transaction.** The call raises when there is one to ask: a courier that takes two seconds would
hold the order's locks for as long.

**What the order keeps is whole.** `Answer.to_snapshot/2` writes the days, the carrier, the zone, the place with its address and what
it cost before a discount. A rate that is renamed later changes no order.

**A country is in one zone of a store**, held by a unique index over the zones that are not deleted, not by a look before the write. A
paused zone keeps its countries. `*` is a member for every other country, and a country named in a zone wins over it.

**A rate has no courier.** It is a price to the buyer; which courier takes the parcel is decided with the label. So a store
can sell "Standard" and change its courier with no word to a buyer.

**Local delivery and boxes are rows, not settings**, since each is checked, has a history and is read by the checkout.

**A postcode of local delivery goes by its parts.** `972` is every code of digits that begins with it, and `E1` is `E1 6AN` but neither
`E10 5AB` nor `E1W 1AA`, which are other districts (`MishkaCommerce.Delivery.Near`).

**A distance is measured by a plugin** (`MishkaCommerce.Plugin.Distance`), never taken from a browser. Without one, local delivery by a
distance is offered to nobody, and its card says so.

**A request to a courier has room for what comes later**: the full address, the box, who sends it, more than one parcel, and the way
back. All of it is optional, so a plugin written now goes on working when the fulfilment fills it.
