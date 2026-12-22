# One call says what a cart may choose, and a price nobody gave is no price

`MishkaCommerce.Delivery.offers/2` answers the checkout, the cart and "Try a cart" alike, so a seller sees what a buyer sees. When the
order is placed the picked offer is worked out again (`choose/3`), never taken from the browser.

What a plugin or a courier does not answer in time, or answers wrongly, is left out with its reason. No last price, no guess and
no zero stands in for it.

**A country is in one zone of a store**, held by a unique index over the zones that are not deleted, not by a look before the write. A
paused zone keeps its countries. `*` is a member for every other country, and a country named in a zone wins over it.

**A rate has no courier.** It is a price to the buyer; which courier takes the parcel is decided with the label. So a store
can sell "Standard" and change its courier with no word to a buyer.

**Local delivery and boxes are rows, not settings**, since each is checked, has a history and is read by the checkout.

A postcode of local delivery is the beginning of a postcode, spaces and hyphens apart: `9720` is all that begin with it.
