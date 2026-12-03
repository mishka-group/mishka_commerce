Page: Shipping: zones, rates, carriers, pickup and local delivery
---
Part of #10, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner sets where the store delivers and what a buyer pays for it: zones of countries with their rates, pickup at the shop, the store's own local delivery, couriers, boxes and what buyers are told about arrival. They see what delivery cost the store in the last 30 days and try a cart to see the delivery step as a buyer sees it. It replaces the "shipping and delivery" settings of the shop platforms people know, on one page.

## Where it sits
- Menu: "Shipping" in the Commerce group, no entry under it.
- Route: `/admin/dashboard/commerce/shipping`.
- Breadcrumb: "Commerce" (#23), then "Shipping".
- Opens from it: a zone name opens #43 with that zone and store; "Open it" in the toast of a new zone opens #43; "The email Ready for pickup" opens #54; "Free delivery in Discounts" opens #51 searched by "Free delivery"; "Open Fulfilment" in a courier drawer opens #44.
- Opens it: the menu, the courier drawer of #44 ("Rates and zones"), the set-up steps of #62, the phone page #68, "Back to Shipping" and the delete of a zone on #43.
- Permission: `admin:dashboard:commerce:delivery`.

## What it holds
1. Store pick (`<storepick/>` of #3) for a master in All stores. The page works on one store.
2. Head line: "N zones with N rates cover N countries." (or "No zone delivers now, so no buyer can finish the checkout."), then "Free delivery at home from <amount>." when a home rate goes free, then "A new price counts for new carts; orders already placed keep theirs."
3. Four tiles: Zones (zones that deliver, with "N rates for N countries"), Parcels in 30 days (with "usual N days at home" or "no parcel yet"), Buyers paid for delivery (with "N parcels went free"), Delivery cost you (couriers cost minus what buyers paid, "after what buyers paid").
4. Card "Where <store> delivers": a pill "N countries of M in the list"; one bar split by zone (share of parcels of the last 30 days, a tooltip per part); then one row a zone: name (link to #43), its countries (the first five and "and N more", or "One country"), share of parcels (or "New"), "N days on the road" (or "no parcel yet"), a "Paused" pill when paused. Under each zone its rates: name, "carrier · how long", the price text ("<price> + <amount> for each kg after the first, free from <amount>", or "Free"), a state pill, and two buttons (stop or start offering, change). A zone that delivers with no rate offered shows "No rate here, so a buyer in this zone cannot finish the checkout." with "Add a rate". A tip line when visitors from countries in no zone reached the checkout in 30 days, with "See them". Slot `commerce:shipping:rates`.
5. Card "Pickup at the shop": pill "N places" or "Off", the switch, the places (name, address, opening hours, "ready in <time>"), each with change and remove, "Add a place", the link to the email, slot `commerce:shipping:pickup`.
6. Card "Local delivery": pill "On" or "Off", the switch, four lines (Where, Price or "Free", Smallest order or "Any order", Arrives), up to 8 postcode chips and "and N more", "Change the area and the price", slot `commerce:shipping:local`.
7. Card "Postage in and out", the last 30 days: two bars (Buyers paid, Couriers cost) and three figures (The gap, Went free: parcels over the free line, For each parcel: the usual courier price).
8. Card "Promised and real": one row a rate (rates made in the last 30 days are left out): name, "says <how long>", the real days, a bar and "N% on time" (amber under 90%), and a tip line.
9. Card "Try a cart" (right column): "Delivered to" chips (the home country, two countries of the first zone abroad, and one country in no zone when there is one), a size switch Small, Usual, Big (1 item, 2 items, 5 items, each with a subtotal and a weight), then the rates the buyer sees: name, "how long · carrier", the price, and "label about <amount>, you keep <amount>" or "you add <amount>". At home it adds "Local delivery" (or "Not offered" under the smallest order) and "Pick up at <first place>" (Free, "no label to buy"). Note: "Zone: <name>. The first rate is picked for the buyer."
10. Card "Couriers" with the plugin badge "Parcel labels": one row a connected courier (name, what it does, "Connected"), two switches, slot `commerce:shipping:carriers`.
11. Card "Boxes": "Add a box"; one row a box (name, inside size, empty weight, "Usual" badge or "Make usual").
12. Card "What buyers are told": three switches.

## Tabs and filters
- No tabs. The "Try a cart" country chips and size switch change only that card.
- Import / Export (`<io/>`): rows are delivery rates, columns Zone, Countries, Rate, Courier, Price, Free from, Price by weight, Takes, State, Pickup place, Pickup hours, Local delivery area; an import matches by "Zone and rate" or "Id".

## Forms
**New zone** (standard form in a drawer; submit "Create"). Sub: "A group of countries that share their delivery rates, in <store>."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Name, for your team | text | yes | Up to 40. |
| Countries | multi select | yes | Only countries in no zone yet. Help: "Move a country on the page of its zone." (#43) |
Save makes the zone with no rate. Toast: "<name> is made. Add a rate so buyers there can check out." with Undo and "Open it".

**New delivery rate** (standard form in a drawer; submit "Create") and **Change the rate** (same fields without Zone; submit "Save"). Sub: "What a buyer in the zone picks at the checkout of <store>."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Name the buyer sees | text | yes | Up to 40. |
| Zone | select | yes | New only. Every zone, a paused one marked ", paused". |
| How long it takes | text | yes | Up to 24. Must hold a number and no decimal: "Use whole days or hours, such as 3 to 5 days." |
| Price | money | no | 0 to 99999. "0 makes it free for everyone." |
| Free from a cart of | money | no | 0 to 999999. "0 means it is never free." |
| More for each kg after the first | money | no | 0 to 9999. "Leave 0 for one price whatever the weight." |
Money steps are 0.01, or 1 for a currency without decimals. Toasts: "<name> is offered at the checkout now." (or "... is made. <zone> is paused, so buyers see it once the zone delivers again."), "<name> is saved. New carts get the new price.", with Undo. With no zone, "New rate" says "Make a zone first: a rate belongs to a zone."

**Add a pickup place** (submit "Add the place") and **Change <place>** (submit "Save"), standard form in a drawer.
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Name the buyer sees | text | yes | Up to 40. |
| Address | text area | yes | Up to 160. |
| Open | text | yes | Up to 60, such as "Monday to Saturday, 10:00 to 18:00". |
| Ready after the payment in | select | yes | 1 hour, 2 hours (default), 4 hours, the next working day. |
An info line: pickup is always free; the buyer picks the place and gets "Ready for pickup" when the order is packed. Toast: "<name> is a pickup place of <store> now." with Undo.

**Local delivery** (standard form in a drawer; submit "Save").
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| The area | choice | yes | "A list of postcodes" or "A distance from the shop". |
| Postcodes | text area | yes, with postcodes | Up to 700. Comma or new line between them; 1 to 60 postcodes, each 2 to 10 letters, digits, spaces or hyphens. |
| Up to | number | yes, with distance | 1 to 100, whole, in km or miles (the unit of Settings #55). From the store address. |
| Price | money | yes | 0 to 9999. "0 makes it free." |
| Smallest order | money | yes | 0 to 99999. "0 means any order." |
| It arrives | select | yes | The same day for an order before 14:00; The next working day; On a day the buyer picks at the checkout. |
Toast: "Local delivery: N postcodes, <price or free>." with Undo.

**Add a box** (standard form in a drawer; submit "Add"). Fields: Name (required, up to 30), Inside size (required, up to 24), Weight when empty (required, 1 to 20000 g, or 0.1 to 700 oz when the store weighs in ounces). Toast: "<name> is added to the boxes."

## Actions
- Stop offering / offer again on a rate: no confirm; toast "<rate> is no longer offered at the checkout." with Undo.
- Remove a pickup place: confirm "Remove <place>?" ("Buyers cannot pick it at the checkout any more. An order that already waits there is still handed over."). The only place cannot be removed: an info toast says to switch pickup off instead.
- See them: a drawer "Countries in no zone": the countries that tried the checkout in 30 days with visitor counts, every country without a zone, and "Make a zone for them" (New zone with those countries filled in).
- A courier row: a drawer (chips Connected and "Account of <store>"; Labels, Tracking, Prices: live or own rates, Pickup time), a note that a courier is a plugin, "Open Fulfilment".
- Make usual on a box; switches. Each switch: toast "<title>: on now." with Undo.
- Switches: Offer pickup at the shop (on), Deliver near the shop yourself (sample per store), Ask the courier for the price of each cart (off; about half a second slower), Insure parcels worth more than <amount> (on; cost on the label, not the buyer), Show when it arrives (on), Same-day sending before 14:00 (on), Show how far the free delivery is (on).
- Every action needs `admin:dashboard:commerce:delivery`.

## States
- Loading: skeleton tiles and cards.
- No zone: the head line says no buyer can finish the checkout; "New rate" asks for a zone first.
- Pills: rate Offered (green), Off (grey), Paused (grey, when its zone is paused); zone Paused; pickup and local delivery On / Off.
- A zone deleted on #43 comes back here with one toast "<zone> is deleted, with its N rates." and Undo.
- Store admin: their store only, no store pick. All stores: the master picks the store first; money is in that store's currency.

## Live
- `commerce:<store>:plugins`: a courier, a rate plugin or a pickup plugin switched on or off adds or removes its rows and slots.
- The 30-day figures are read on load; no topic of #3 moves them.

## Rules
1. A country is in at most one zone. A buyer sees the offered rates of the zone their address is in; a country in no zone reads "We do not deliver to <country> yet."
2. A paused zone offers no rate; orders already placed still go out.
3. A rate costs: 0 when the cart subtotal is at least "Free from" (and Free from is above 0); otherwise Price plus "each kg after the first" times (whole kg rounded up, minus 1, never below 0).
4. The weight of the usual box is added to the items, so the label is right.
5. "Free delivery at home from" is the lowest "Free from" of the offered rates of the home zone that have a price; none means no free line.
6. A change of a rate counts for new carts; orders keep the delivery they paid for.
7. Pickup is always free, buys no label, and is offered only for an address in the home country. A pickup offer needs at least one place.
8. Local delivery is offered only inside its area, and only from the smallest order up.
9. The first offered rate is picked for the buyer at the delivery step.
10. Money is an integer in minor units with the store currency; an amount that rounds to nothing is "Free".

## Data
- Reads: `ShippingZone`, `ShippingRate`, `PickupPoint`, `Carrier`, `Shipment` and `TrackingEvent` (days on the road, on time), `Order` (delivery paid, 30 days), `StoreProfile` (switches, local delivery rule, boxes, weight unit, home country), the country list of the CMS, the site's visits (countries in no zone).
- Writes: `ShippingZone`, `ShippingRate`, `PickupPoint`, `StoreProfile` keys through `Settings.define/3`.
- Aggregates: `zones` and `rates` (offered) are shared numbers that #35, #38, #55 and #62 also show, from one aggregate; one grouped aggregate on `Shipment` by zone over 30 days gives parcels, share, days and on time; one sum of delivery paid and courier cost.

## How to build it
- Shape: custom settings page (#3); zones with their rates, places and boxes are gervaz tables in card form; every form is a standard gervaz form in a drawer.
- Reads by `assign_async` per card: zones and rates (one read with rates loaded), places, the 30-day aggregate, couriers from the plugins. About five queries.
- Plugin points (mishka_installer, names in `MishkaCommerce.Events`):
  - `commerce:shipping:rates`: a rate worked out by code (a live courier price). Gets `%{site_id, zone, cart, address, rates}`, returns the rates list; fired at checkout and in "Try a cart".
  - `commerce:shipping:pickup`: pickup points of a plugin (lockers, a partner counter). Gets `%{site_id, address, places}`, returns places.
  - `commerce:shipping:local`: another way to bring orders (slots, a bike courier). Gets `%{site_id, address, cart, options}`, returns options.
  - `commerce:shipping:carriers`: a courier with labels, tracking and prices; it keeps its own keys per store.
- A point that cannot run, raises or times out follows the rule of #1 (it is never the same as no plugin): its slot shows a short error line, and at the checkout its rates are not offered and a warning is logged.
- Import of rates runs as an Oban job with a dry run, listed in Activity.
- Tests: rate cost for a light, a heavy and a large cart; free from a cart; paused zone; country in no zone; pickup only at home and never with a label; remove the last place refused; postcode checks; local delivery below the smallest order; New rate with no zone; Undo of each change; a master picks a store; a store admin sees one store; a plugin rate appears through `commerce:shipping:rates`.

## Depends on
- Stage #10; carts from #8 for "Try a cart" and the checkout; Settings #55 (weight unit, store address).
- Pages: #43, #44, #51, #54, #62, #68.

## Decisions taken in the design
- Zones hold countries only; postcodes are used only by local delivery.
- Pickup and local delivery are settings of the store, not zones.
- Live courier prices are off by default and shown next to the store's own rates.
- Parcels over a set worth are insured by default, paid by the store.
- The first offered rate is picked for the buyer.
- Open: "Parcels in 30 days", the on-time percents and the visitor count in the gap tip are fixed numbers in the page; count them from `Shipment`, `TrackingEvent` and the site's visits.
- Open: the insurance line and the same-day hour (14:00) are fixed; say if they are fields.
- Open: no resource holds boxes; the page keeps them as a store setting.
- Open: the default of "Deliver near the shop yourself" differs by store in the page; pick one.
- Open: the gap drawer says a zone can hold "every other country", but the New zone form has no such choice.

## Done when
- [ ] A zone with three rates gives the right price for a light, a heavy and a large cart in "Try a cart" and at the checkout.
- [ ] A country in no zone shows "We do not deliver" and the gap drawer lists it.
- [ ] Pickup places can be added, changed and removed, but never the last one.
- [ ] Local delivery by postcodes and by distance validates and shows only inside its area.
- [ ] Pausing a rate or a zone takes it off the checkout and Undo brings it back.
- [ ] Import / Export of rates gives a file and reads it back with a dry run.
- [ ] The zone and rate counts match #35, #38, #55 and #62.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
