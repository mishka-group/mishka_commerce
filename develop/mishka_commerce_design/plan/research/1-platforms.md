Research 1 of 5: the shop platforms compared with the admin design.

# Platform comparison for the admin design (42 screens)

Tags: [W] = checked on the web (help centre, docs, vendor pages), [K] = from my own knowledge, not re-checked. "Not found" means I grepped all 42 pages and data files and saw nothing; a plugin slot may still exist.

What the design already has (so it is not repeated below): orders with manual orders, partial and split shipments, refunds, returns with refund / swap / store-credit choice, disputes, packing slips, invoices, tags and notes; stock with batches and a ledger; discounts (codes, automatic, schedules); abandoned carts with win-back; customers with segments, block, erase, notes; zones, rates, live rates, labels, duties; providers, payouts, tax report, SEO, redirects, custom fields, languages, emails, roles from the CMS, Activity log, webhooks and API keys, import/export on every page, phone layout, live view, order flow and rules, plugin slots everywhere. Gift cards, subscriptions and loyalty are plugins.

## A. Missing and worth having (most valuable first)

1. **Edit an order after it is placed** (add or remove lines, change address or shipping; the difference becomes a charge or a refund). Shopify [W], Medusa [W, behind a flag], Woo, BigCommerce, Saleor [K]. Merchants fix mistakes daily and today must cancel and re-make. Fits: One order (Order).
2. **Order risk signal** (low/medium/high with reasons, hold fulfilment until reviewed). Shopify [W]; Woo and BigCommerce via payment provider or plugins [K]. Design only counts "Blocked as risky" payments. Fits: Order, Orders list column, Rules (a built-in "hold if high" switch); provider supplies the score, so it is a slot answer.
3. **Saved views on lists** (filters, columns, sort, saved per person, shown as tabs). Shopify, Saleor [K]. Merchants repeat the same 5 searches. Fits: Orders, Products, Customers, Stock.
4. **Back-in-stock alerts and pre-order** (button turns to "Pre-order" when sold out; email when back). Wix [W]; Shopify, Woo via apps [K]. Sold-out visits currently end in a loss. Fits: Product (stock section), Stock, Emails.
5. **Reports page** (sales by product/variant/collection, discounts used, tax collected, payments by method, stock value, buyers by source; each exportable). Shopify, BigCommerce [K]; Woo Analytics exists but lacks cart and conversion data [W]. Overview has cards only. Fits: new screen "Reports" under Overview.
6. **Tax-exempt buyers and tax ID check** (VAT/GST number on a buyer, exempt flag, reverse charge). Shopify, Woo, BigCommerce [K]. Not found. Fits: Customer + Tax.
7. **Product feeds** (Google/Meta/marketplace XML or CSV, per store and language, with a "what is missing" check). Shopify (channel apps), Woo, BigCommerce, Wix [K]. Fits: Storefront, one "Feeds" card; extra channels stay plugins.
8. **Analytics and ad pixels** (GA4, Meta, TikTok, with cookie consent) set once per store. All platforms [K]. Fits: Settings or Storefront, one card.
9. **Search and filter setup** (filters per collection, synonyms, "searches with no result" list). Shopify (Search & Discovery app), BigCommerce [K]. Overview already shows top searches, so the fix step is missing. Fits: Storefront.
10. **Related and "goes well with" products** picked by hand or rule. Woo upsells/cross-sells, BigCommerce related products [K]. Fits: ProductEdit.
11. **Local pickup and same-area delivery** (pickup place, ready-for-pickup email and order step, delivery area and day). Shopify [K], Medusa and Saleor via fulfilment options [K]. Not found. Fits: Shipping (zone method) + Fulfilment lane.
12. **Credit note on refund** (numbered document, linked to the invoice). Craft/Woo plugins, accounting-driven shops [K]. Fits: Order/Return documents; Payouts export.
13. **Policy pages starter** (refund, shipping, privacy, terms, filled from store details, linked in footer and checkout). Shopify, Wix [K]. Fits: Storefront shop pages.
14. **Customer merge and duplicate finder.** Shopify [K]. Fits: Customers.
15. **Bundles / kits** (one product made of others, stock from the parts). Shopify Bundles, Woo extension [K]. Fits: ProductEdit kinds (slot exists).
16. **Reusable records** (brand, size guide, ingredient list) referenced from products; Shopify metaobjects [K], Contentful content models [K]. Fits: Custom fields (a "record type" next to field types).
17. **Per-language publish state** (a translation can be draft, optional, "source changed, check"). Contentful locale-based publishing and optional locales [W]. Fits: Languages.
18. **Test orders / preview as buyer** (a test mode marker so test payments never count in reports). Shopify test orders [W]. Fits: Orders filter + Provider test switch.
19. **Bulk edit grid** (price, stock, tags, status on many variants in a table). Shopify, Woo, BigCommerce [K]. Design has bulk tag and variant fill; no grid. Fits: Products.
20. **Shopify/BigCommerce import** next to the WooCommerce one (CSV or API). [K] Fits: Products import (slot `commerce:io:sources`).

## B. Present but thinner than the others

1. **Store credit**: Shopify has balance on the profile, expiry, split refund, transactions and balance reports, segments [W]. Design: only a return choice. Add balance and expiry on Customer.
2. **Stock locations**: Medusa [W], Saleor [W], Craft (up to five) [W], Shopify [K] all give counts per place and transfers. Design: a slot only. Add 2-3 places with per-place counts and one transfer form; leave full warehouse work to the plugin.
3. **Gift cards**: Saleor [W], Shopify [K]: balance, expiry, codes, send by email, report of outstanding balance. Design: a product kind only. Add an outstanding-balance card.
4. **Discount kinds**: Saleor bulk code generation and scheduled promotions [W]; Shopify buy-X-get-Y, shipping, stacking rules [K]. Check bulk code generation and the "can combine" rule.
5. **Returns**: Shopify self-serve request from the order page, merchant approves or declines [W]. Design has the flow; check the buyer side in the Storefront.
6. **Customer privacy**: Shopify has "request customer data" and "erase" with a hold when recent orders exist [W]. Design has erase; add data export and a request log.
7. **Order timeline for staff**: comments with mentions and attachments (Shopify [K]).
8. **Email campaigns**: Segments exist; Shopify Email, Wix Automations [K] send a one-off message to a segment. Keep as a plugin slot unless Automation covers it.
9. **Abandoned cart rules**: Wix waits an hour and needs an email [W]. Check that Carts shows the wait and consent rule.
10. **Product import/export of custom fields**: Webflow users report exports lose reference fields [W]; check yours export every field.

## C. Where they are too complicated

1. **Shopify**: returns, exchanges, edits and refunds follow the same limits but live in different screens [W]. One order page with one "Change this order" button.
2. **Woo**: needs extensions for subscriptions, bookings, invoices, feeds, analytics gaps [W]. Keep core small and one plugin list with health status (you have Extend).
3. **Webflow**: no locations, no purchase orders, no custom checkout fields without apps [W]. You already have slots; keep them visible.
4. **BigCommerce**: price lists, customer groups, storefronts and B2B Edition are four concepts for one price [W]. Offer one "who pays what" rule per store.
5. **Medusa**: order edits behind a feature flag, claims, exchanges, returns as separate objects [W]. Keep one return flow with outcomes (money, swap, credit).
6. **Shopify Markets/Flow/apps**: country, currency, language and tax set in separate places [K]. Languages and currencies is already one board; keep it.
7. **Saleor**: channels, warehouses and permission groups must be linked by hand [W]. Keep "store" as the one unit.
8. **Woo/Shopify settings sprawl**: dozens of settings tabs [K]. Keep Settings on one page of plain switches.

## D. Leave out, plugin slot only

- **POS and in-person payments**: another business; a plugin on the order and payment slots.
- **Multi-vendor marketplace**: payouts per seller, commissions; plugin.
- **B2B price lists, company accounts, quotes**: BigCommerce B2B, Shopify B2B [W/K]; plugin on the price event.
- **Warehouse management** (bins, picking waves, purchase orders): plugin on stock locations.
- **Own tax engine**: use provider or a tax service slot.
- **Loyalty, referral, wishlist**: plugins (already loyalty).
- **Native AI helpers**: they come from the automation product.
