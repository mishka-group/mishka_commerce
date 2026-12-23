# Delivery: a guide of the area

Read this before you change `lib/mishka_commerce/delivery/`, its pages, or call it. The calls with every option are in the
moduledoc of `MishkaCommerce.Delivery`; why it is so is in [ADR 0030](../adr/0030-one-call-says-what-a-cart-may-choose.md).

## Where things are

| What | Where |
|---|---|
| what the checkout, the shop and the Overview call | `delivery/delivery.ex` |
| what is asked and what is answered | `delivery/request.ex`, `delivery/answer.ex`, both made by `builder/1` |
| the price of a cart: rates, couriers, local, pickup, in that order | `delivery/rates.ex` |
| the kinds of a price, and plugins' kinds | `delivery/kinds.ex`, `plugin/rate.ex` |
| couriers | `plugin/carrier.ex`, whose `Offer` is what one answers; the list of a store `delivery/courier_row.ex` |
| who is near the shop | `delivery/near.ex`, and `plugin/distance.ex` for a store that goes by a distance |
| the most a price may be | `Kinds.most/2`, from `__helpers/worth.ex` |
| what every product page asks, kept in memory | `delivery/told.ex` |
| which country is in which zone | `delivery/places.ex`, the only writer of `zone_country.ex` |
| the rows | `shipping_zone.ex`, `shipping_rate.ex`, `pickup_point.ex`, `local_delivery.ex`, `box.ex`; lists and forms in `__fragments/` |
| the pages | `live/admin/dashboard/shipping/`, `shipping_zone/`; words, cells, moves and "Try a cart" in `parts/delivery/` |
| the sample stores | `delivery/samples.ex` |
| test verbs | `MishkaCommerce.Test.Delivery` |

## The calls, and what they promise

| Call | Promise |
|---|---|
| `offers(facts, opts)` | what the cart may choose and what each costs, for a buyer with or without an address. Writes nothing. It asks plugins: no transaction may be open |
| `choose(facts, key, seen: price)` | the picked offer, worked out again, `seen: nil` for who saw no price. Only `{:ok, offer}` is agreed: freeze that. `:changed` shows both prices and asks, `:again` lets the buyer press again, `:refuse` goes back to the delivery step. Call it before the order's transaction |
| `Answer.to_snapshot(offer, off_minor: n)`, `Request.of_snapshot/3` | the way to and from `MishkaCommerce.Carts.Snapshot`. `off_minor` is what a discount takes off the delivery (`Offers.Applied`, `delivery_off_minor`) |
| `why_none(answer)` | what a buyer reads when nothing is offered |
| `promise(%{site_id:, subtotal:})` | what the product page and the cart may say, by the three switches |
| `ready(site_id)` | `:ok`, `{:missing, why}` for what keeps a buyer at home from the checkout, or `{:unweighed, products}` where a price goes by weight and products have none, for the Overview |

`status` of an answer is `:offered`, `:no_zone`, `:zone_paused`, `:no_rate` or `:nothing_to_send`, for a cart of files. An offer with
`depends_on` is for a part of the zone only and is shown before the address is known; it falls away or stays once it is.

The tax of the delivery is the tax's: hand the price to `MishkaCommerce.Pay.Tax.calculate/3` as `:delivery`, and the store's setting
decides whether it is taxed. The delivery says no more about tax than its price.

`subtotal` counts all the lines after their discounts, a file too: "free from 80" is about what the buyer spends.

## What must stay true

1. "Try a cart" and the checkout ask the same call. Nothing else works a price out.
2. An amount is in the currency of the store ([money.md](money.md)): another one is refused by the action and the table, a
   courier's makes its answer wrong, and a cart's is `{:error, :another_currency}`. The snapshot of a cart and the orders still have
   whole numbers: `Delivery.Helpers.WholeNumbers` stands between, and goes with them.
3. A country is in one live zone of a store. The database says so (`at_once_test.exs` runs the race on real connections).
4. A plugin that is slow, raises or lies is left out with its reason. The others stay. No price is invented.
5. A zone that delivers has a country in it, so the last one cannot be let out. Pause the zone or delete it.
6. A kind keeps only what it uses (`Changes.OfItsKind`): a price by the cart keeps no weight.
7. A weight that is not known is `nil`, never 0, from the product to the courier.
8. No plugin is asked inside a transaction: `offers/2` and `choose/3` raise there when one would be.
9. An undo of a form names the version its save made, so it never takes back what somebody else saved after it.
10. What a plugin raised is told by `MishkaCommerce.Failure`, with no word of the buyer.

## Traps

- A page of a zone works in the zone's store, for a master on All stores too: tables and forms get `@user`, not `@current_user`.
- `CountryRow` and `CourierRow` have no table. Their actions say `countable: false` and their tables `show_total false`, since
  such a data layer cannot count. A press on a country sends where it should be, not "the other way".
- Undo of a deleted zone stands on Shipping (`?deleted=<id>`), for a minute after it was deleted.
- `preload always` of gervaz takes names only, so the unit of weight is the calculation `weight_unit`.
- The steps of a price are kept with string keys, as every map of a plugin is.
- A distance comes from a plugin or from code of the server, never from a browser. Commerce looks no address up on a map.
- A paused home zone still offers pickup and local delivery: only its rates and the couriers rest. The question before the pause says so.
- `SealSecrets` stays on the `data` of a rate though `Kinds.cast/3` refuses a kind with a secret: the first is what `secrets_test.exs`
  asks of every column a form of a plugin's struct writes, the second tells the seller.
- `guardedstruct` hands the rows of `steps` back with atom keys once all are whole. A field that draws them goes through `Shapes.to_data/1`.
- `Told` is dropped by a notice, so a test that changes a rate and asks `promise/1` waits for it with `:sys.get_state(Told)`.
