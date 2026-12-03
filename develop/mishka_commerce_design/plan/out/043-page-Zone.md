Page: One shipping zone: the countries of a zone and its rates
---
Part of #10, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner opens one zone to see how its parcels do (how many, how long on the road, how many arrive on time, what delivery cost), to change its rates, to move countries in and out of it, and to set customs for a zone abroad. It is the "shipping zone" of the shop platforms people know, with the numbers of its own parcels next to the settings.

## Where it sits
- Menu: not a menu link; it lights "Shipping".
- Route: `/admin/dashboard/commerce/shipping/:id`. The store comes with the link (the zone ids repeat across stores) or from the store pick.
- Breadcrumb: "Commerce" (#23), "Shipping" (#42), then the zone name.
- Opens it: a zone name on #42, "Open it" in the toast of a new zone on #42, the phone page #68.
- Opens from it: a parcel row opens #27; "All orders" opens #26; the rows of "Without a courier" open #42; "Back to Shipping" and "Delete the zone" open #42.
- Permission: `admin:dashboard:commerce:delivery`.

## What it holds
1. Store pick for a master in All stores: picking a store opens its first zone.
2. Head: the zone name, a pill "Delivers" (green) or "Paused" (grey), and the line "A zone of <store> · N countries · N rates offered · N% of the parcels" ("paused, no rate offered" when paused).
3. Four tiles: Parcels in 30 days ("N% of all parcels"), On the road (usual days, "from handed over to delivered"), Arrive on time (percent, "inside what the rate says", amber under 90%), Delivery cost you (couriers cost minus what buyers paid). With no parcel the tiles say "No parcel yet".
4. Card "Rates of this zone": a table with the columns Rate (name, "carrier · how long"), Price (the price text of #42), Picked (share of buyers who picked it, with a bar, or "New" for a rate made lately), State (Offered, Off or Paused), and three buttons (stop or start offering, change, delete). Warnings: "The zone is paused, so none of its rates is offered. Buyers there are told the store does not deliver to them for now." and "No rate is offered, so buyers in this zone cannot finish the checkout." Footnote: "A change counts for new carts. Orders that are placed keep the delivery they paid for."
5. Card "Countries": the line "N countries in this zone. A country is in one zone at a time: ticking one that is in another zone moves it here.", a search "Search a country…", a region switch (All, Americas, Europe, Asia, Oceania, Gulf, Africa), and a grid of tick boxes, 12 a page, the countries of this zone first. Each says "Home country", "In this zone", "In <other zone>" or "In no zone". Paging "Earlier" and "Later" with "Page N of M · N countries".
6. Card "Latest parcels to this zone": up to 5 orders with a delivery to a country of the zone: order number, buyer name and place, the rate name, what the buyer paid for delivery (or "Free"), the fulfilment pill. A row opens #27. Link "All orders". Empty: "No order went to this zone yet."
7. Dark card "A parcel to <zone>": the usual days on the road in large type, a bar chart of 8 days (share of parcels for each day, the last two amber), the first and last day under it, and two figures: On time, Lost or sent back.
8. Card "Postage of this zone", the last 30 days: Buyers paid, Couriers cost, The gap, For each parcel, and a tip line (at home: how much of the gap is free delivery; abroad: a price by weight or a higher first kg closes the gap).
9. Card "Without a courier", only on the home zone: two rows that open #42: "Pickup at the shop" (the places, "always free", pill "N places" or "Off") and "Local delivery" (area, price, smallest order, pill "On" or "Off").
10. Card "Customs", only on a zone abroad, with the plugin badge "Parcel labels": two switches for this zone and three lines: Made in (the home country), Product codes (from the product field "customs code"), Worth on the form (what the buyer paid, without delivery).
11. Card "This zone": Store, Countries (count), Rates ("N rates, N offered"), Courier; buttons "Rename" and "Delete the zone"; slot `commerce:zone:side`.

## Tabs and filters
- Countries: search by name or by the two-letter code (exact), region switch, paging of 12. Search and region set the page back to the first. Nothing found: "No country fits", "Nothing fits "<text>".", button "Show all countries" clears search and region.
- Export (`<io1/>`, export only): "this zone", columns Country, Rate, Courier, Price, Free from, Price by weight, Takes.

## Forms
**New delivery rate** and **Change the rate**: the same forms as #42 (rules and fields there). "New rate" on this page starts with this zone picked.

**Rename the zone** (standard form in a drawer; submit "Save"). Sub: "Only your team sees this name."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Name | text | yes | Up to 40. |
Toast: "The zone is called <name> now." with Undo.

## Actions
- Pause the zone: confirm "Pause <zone>?" ("Buyers with an address in <country or these N countries> are told that the store does not deliver there for now. Orders that are placed still go out."). Toast "<zone> is paused." with Undo. "Deliver again" has no confirm: "<zone> delivers again."
- New rate: opens the rate form with this zone.
- Stop offering / offer again on a rate: as on #42, with Undo.
- Delete a rate: confirm "Delete <rate>?" ("Buyers in <zone> cannot pick it any more. Orders that used it keep it."), adding "It is the only rate on offer in the zone: without one, nobody there can check out." when so. Toast "<rate> is deleted." with Undo.
- Tick a country: adds it ("<country> is added to <zone>.") or moves it from its zone ("<country> moved from <other> to <zone>."); untick takes it out ("<country> is out of <zone>. It is in no zone now."). Each with Undo. Refused with a toast: taking out the only country of this zone, and taking the only country of another zone.
- Customs switches: "Collect duties at the checkout" (off: the buyer pays them with the order, so the courier asks for nothing at the door), "Print the customs form with the label" (on: filled from the products).
- Delete the zone: a drawer (chips: N countries, N rates; "Its N countries will be in no zone, so buyers there cannot check out. Its N rates go with it. Orders that are placed are not touched."; note "You go back to Shipping, where Undo brings the zone back."), button "Delete the zone". It opens #42, which shows the toast with Undo once.
- All need `admin:dashboard:commerce:delivery`.

## States
- Loading: skeleton tiles and cards.
- Not found: "This zone is not here any more" ("It was deleted, or it belongs to another store. Its countries are in no zone until you add them to one."); with no zone at all: "<store> has no zone yet" ("Make one on Shipping: a zone is a group of countries with its own rates."). Both with "Back to Shipping"; no actions.
- A new zone: tiles say "No parcel yet", share "New", the parcels list is empty.
- Pills: zone Delivers / Paused; rate Offered / Off / Paused; fulfilment pills as on #44.
- Store admin: their store only. All stores: the zone of the picked store; a zone id found in another store opens that store.

## Live
- `commerce:<store>:plugins`: the "Parcel labels" plugin switched off removes the Customs card and the courier line.
- No other topic of #3 lists this page: the tiles and "Latest parcels" are read on load (see Decisions).

## Rules
1. A country is in exactly one zone or in none. Ticking a country of another zone moves it.
2. A zone keeps at least one country; the only country of a zone cannot be taken out or moved away. To stop delivering there, pause or delete the zone.
3. A paused zone offers no rate; placed orders still go out.
4. Deleting a rate or a zone never changes placed orders; a deleted zone's countries are in no zone.
5. "Picked" counts only offered rates; a rate made lately shows "New" until it has orders.
6. "Arrive on time" counts parcels delivered inside the days the rate says.
7. The worth on the customs form is what the buyer paid, without delivery.
8. The home zone is the zone that holds only the home country of the store; every other zone is abroad.
9. Money is an integer in minor units in the store currency.

## Data
- Reads: `ShippingZone` (name, countries, paused), `ShippingRate`, `Shipment` and `TrackingEvent` (days, on time, lost or sent back), `Order` (latest 5 to the zone, delivery paid), `Customer` and `Address` (name, place), `PickupPoint` and `StoreProfile` (local delivery, customs switches per zone), the country list of the CMS.
- Writes: `ShippingZone` (name, countries, paused, delete), `ShippingRate`, `StoreProfile` (customs switches of the zone).
- Aggregates: one grouped aggregate on `Shipment` of the zone over 30 days (count, days spread, on time, lost); one on `Order` for the pick share of each rate; one sum of delivery paid and courier cost.

## How to build it
- Shape: the page is a detail template: the rates, the countries and the parcels are gervaz tables in card form, rename and the rate forms are standard forms in a drawer, delete is a confirm drawer.
- Reads by `assign_async`: the zone with rates, the 30-day aggregate, the latest parcels (stream, limit 5), the countries page. About five queries; the country grid pages in memory from the CMS list.
- A country move writes both zones in one Ash action, so a move is never half done.
- Plugin point `commerce:zone:side`: a card of a plugin (duties, a local holiday calendar). It gets `%{site_id, zone}` and returns a component.
- Tests: tick, untick and move a country; refuse the only country both ways; pause and deliver again; delete a rate with the only-rate warning; delete a zone and Undo on #42; not found and no zone states; search by name and by code; paging; customs card only abroad and "Without a courier" only at home; a master with the store in the link.

## Depends on
- Stage #10; #42 (the rate forms and the list); #44 for the fulfilment pills; the "Parcel labels" courier plugin for Customs.
- Pages: #42, #26, #27, #44, #68.

## Decisions taken in the design
- The zone page is mostly numbers of its parcels; the settings of a rate stay in the same drawer as on #42.
- Countries are picked from a grid by region, not typed.
- Deleting a zone sends the person back to Shipping, where Undo waits.
- Customs switches belong to a zone, not to the store.
- Open: #3 shapes this page as a standard form with a nested list of rates; the page is a detail page. Say which one wins.
- Open: the day chart, on time, lost or sent back, the pick share and the postage figures are fixed numbers or ratios in the page; count them from `Shipment`, `TrackingEvent` and `Order`.
- Open: say whether "Latest parcels" should follow `commerce:<store>:orders`; #3 does not list this page as a listener.
- Open: the courier shown under "This zone" is fixed by home or abroad; say whether a zone names its courier.

## Done when
- [ ] Ticking a country adds or moves it, and the only country of a zone cannot leave.
- [ ] Pause, deliver again, rate delete and rename work with Undo.
- [ ] Deleting a zone returns to #42 with Undo that brings it back with its rates.
- [ ] The tiles and the parcel list match the shipments of the zone.
- [ ] Customs shows only on a zone abroad, "Without a courier" only on the home zone.
- [ ] A missing zone shows the not found state with "Back to Shipping".
- [ ] The export of the zone gives its countries and rates.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
