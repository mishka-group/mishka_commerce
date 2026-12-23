# A product keeps whether it is sold out and its least price

Two facts of a product were worked out from its variants, their stock and the parts of a set each time somebody asked. One product
costs nothing. A collection by "not sold out" or by price, or a list in the order of the price, asked it for every product of the
store: with 100,000 products 1 to 5 seconds for one page. So `Product` has two columns, `sold_out` and `price_from`, with an
index for the price.

They are written **in the transaction that changed the stock or the price**, by one module, `Catalogue.OnSale`. A hold, its end,
an order, a shipment, a return, a count and its undo all pass `Stock.Signals.look/2`, or call `OnSale` where they do not; a save
of a product, a new price and a set that follows its parts call it too. Nobody can read a late one, so this is no cache that a
job fills. A product is written only when a fact changed, so most sales read one row more and write nothing.

- **One price and one answer are right**, since a store has one currency (its profile) and sells the sum of all its places.
  A price for each currency or a stock a buyer sees for each place would need a row for each, beside these.
- **Two at once**: the last units of two variants of one product sold at the same moment each saw the other's as there. So the
  products are locked before they are looked at: those that are no sets first, then the sets, each by id, and always after the
  levels of the stock. `on_sale_at_once_test.exs` runs buyers, orders, counts and the save of a set against each other,
  and the one of `orders` whole orders, their cancels and a new price. That one found that a set held its parts before it had the lock of
  the store's events, which a new price has first: `EventLock.wait/2` comes before the parts now.
- **How many of its variants** are on sale, low and sold out are kept beside them, in the same write: `on_sale_variants`,
  `low_variants`, `sold_out_variants`. The tabs and tiles of Products add them up over the live products; before that they asked the
  stock of every variant of the store. The number a variant is low from ends in `OnSale` too.
- **The check stays**: `sold_out_now`, `price_from_now`, `on_sale_now`, `low_now` and `gone_now` still work them out, `OnSale.mend/1` compares and sets right, a hundred
  products at a time, once for a store at the start of a node (100,000 products of an older version took 99 seconds, a store that is right 1.3) and by
  "check and repair" of the extension. `assert_adds_up/1` of the test kit fails when one is off.

What is in a collection is still asked each time and never kept ([0032](0032-what-is-in-a-collection-is-asked-each-time.md)).

The other ways: a job that fills them, late when it matters most, as the last one is sold; a trigger of the database, which no
extension of the CMS has and nobody would look for; an index alone, which cannot reach over three tables.
