Stage C6: delivery (zones and rates, pickup, fulfilment, shipments)
---
Part of #1. Needs #9. Pages: #42, #43, #44, #45. What every page shares: #3.

## Goal
An order reaches the buyer: by a carrier, by the shop's own delivery, or picked up.

## Steps
- [ ] Resources: `ShippingZone`, `ShippingRate`, `Carrier`, `PickupPoint`, `LocalDelivery` (one rule a store: postcodes or distance, price, smallest order), `Box`, `Shipment`, `ShipmentLine`, `TrackingEvent`.
- [ ] Shipping page as a settings page with tables: zones and rates (flat, by weight, free from an amount), carriers, pickup places, local delivery by postcode or distance.
- [ ] Fulfilment as lanes over the same live rows as Orders (needs the lanes template of #19), with a list view.
- [ ] One shipment as a detail template: label, hand-over, tracking steps; a label is bought only for an order that can be packed.
- [ ] Pickup: "ready for pickup" with an email, then "handed over"; no label.
- [ ] Events: `commerce:shipping:rates`, `commerce:shipping:carriers`, `commerce:fulfilment:carriers`, `commerce:shipment:before_label`, `commerce:shipment:moved`, `commerce:shipment:actions`.

## Done when
- [ ] A zone with three rates gives the right price at checkout for a light, a heavy and a large order.
- [ ] An order is packed, handed over and delivered; the buyer gets each email once.
- [ ] A pickup order never asks for a label.
- [ ] A test carrier plugin adds live rates through `commerce:shipping:rates`.
