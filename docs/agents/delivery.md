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
| couriers | `plugin/carrier.ex`; the list of a store `delivery/courier_row.ex` |
| which country is in which zone | `delivery/places.ex`, the only writer of `zone_country.ex` |
| the rows | `shipping_zone.ex`, `shipping_rate.ex`, `pickup_point.ex`, `local_delivery.ex`, `box.ex`; lists and forms in `__fragments/` |
| the pages | `live/admin/dashboard/shipping/`, `shipping_zone/`; words, cells, moves and "Try a cart" in `parts/delivery/` |
| the sample stores | `delivery/samples.ex` |
| test verbs | `MishkaCommerce.Test.Delivery` |

## The calls, and what they promise

| Call | Promise |
|---|---|
| `offers(facts, opts)` | what the cart may choose and what each costs, for a buyer with or without an address. Writes nothing. It asks plugins: no transaction may be open |
| `choose(facts, key, opts)` | the picked offer, worked out again, or a sentence that says it is gone. Call it before the order's transaction and freeze what it answers |
| `Answer.to_snapshot/1`, `Request.of_snapshot/3` | the way to and from `MishkaCommerce.Carts.Snapshot` |
| `why_none(answer)` | what a buyer reads when nothing is offered |
| `promise(site_id, subtotal)` | what the product page and the cart may say, by the three switches |
| `ready(site_id)` | `:ok`, or what keeps a buyer at home from the checkout, for the Overview |

`status` of an answer is `:offered`, `:no_zone`, `:zone_paused` or `:no_rate`. An offer with `depends_on` is for a part of the zone
only and is shown before the address is known; it falls away or stays once it is.

## What must stay true

1. "Try a cart" and the checkout ask the same call. Nothing else works a price out.
2. An amount is a whole number of the store's currency's smallest unit. The yen has none smaller.
3. A country is in one live zone of a store. The database says so (`at_once_test.exs` runs the race on real connections).
4. A plugin that is slow, raises or lies is left out with its reason. The others stay. No price is invented.
5. A zone that delivers has a country in it, so the last one cannot be let out. Pause the zone or delete it.
6. A kind keeps only what it uses (`Changes.OfItsKind`): a price by the cart keeps no weight.
7. What a plugin raised is told by `MishkaCommerce.Failure`, with no word of the buyer.

## Traps

- A page of a zone works in the zone's store, for a master on All stores too: tables and forms get `@user`, not `@current_user`.
- `CountryRow` and `CourierRow` have no table. Their actions say `countable: false` and their tables `show_total false`, since
  such a data layer cannot count. A press on a country sends where it should be, not "the other way".
- Undo of a deleted zone stands on Shipping (`?deleted=<id>`), for a minute after it was deleted.
- `preload always` of gervaz takes names only, so the unit of weight is the calculation `weight_unit`.
- The steps of a price are kept with string keys, as every map of a plugin is.
- A distance is known only to a caller that gives it. Commerce looks no address up on a map.
