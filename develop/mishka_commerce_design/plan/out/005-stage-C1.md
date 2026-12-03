Stage C1: the catalogue (products, variants, bundles, collections, stock)
---
Part of #1. Needs #4. Pages: #29, #30, #31, #32, #33, #34. What every page shares: #3.

## Goal
A store has products a person can make, find, change and count.

## Steps
- [ ] Resources: `Product`, `OptionType`, `Variant` (SKU, price, compare-at price, cost, barcode, weight), `ProductText` per language, `Photo`, `Bundle`, `Collection`, `CollectionRule`, `Location` (a place that holds stock), `StockLevel`, `StockMove`, `Batch` (on its way), `BackInStockRequest` (tell me when it is back), related products.
- [ ] Stock rules: "to sell" is the shelf minus what open orders hold; a batch is received; a count of the shelf corrects it; a move between places. Each change is a StockMove, never an edited number.
- [ ] When sold out: stop, pre-order with a ship-by date and a cap, or "tell me when it is back" with the emails sent when a batch is received.
- [ ] Collections by hand or by rule, computed live; drag to reorder where the order is by hand.
- [ ] The product editor as a gervaz form: `:wizard` for a new product (each step saves a draft), `:tabs` for an existing one; the variant matrix as a custom field type.
- [ ] One state per language (live, draft, not translated) on the language editions of the CMS.
- [ ] The bulk edit grid and the saved views of Products and Stock (needs #19).
- [ ] Events: `commerce:product:before_publish`, `commerce:product:published`, `commerce:stock:before_move`, `commerce:stock:ran_low`, `commerce:stock:came_back`, `commerce:collections:rules` (a rule kind of a plugin), `commerce:product_edit:sections`, `commerce:product_edit:kinds`.
- [ ] On Mishka Cloud the product cap of the plan is asked from the plan (#16), never hard coded here.

## Done when
- [ ] A product with three options and its variants is made in the wizard, published, and shows in Products, Stock and its collection by rule.
- [ ] Two orders cannot both take the last unit (a test with two processes).
- [ ] A bundle's stock follows its parts; a move between places keeps the total.
- [ ] A plugin refuses a publish through `commerce:product:before_publish`, and a failing plugin also refuses it.
