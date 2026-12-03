Stage C3: the storefront (kit components, shop pages, search, feeds, policies, languages)
---
Part of #1. Needs #5. Pages: #38, #39. What every page shares: #3.

## Goal
A visitor sees the shop: pages made by the installer from shop blocks, in the languages of the site.

## Steps
- [ ] The kit bundle of shop blocks for the page builder: product card, product grid, product page parts (photos, options, price, buy button, related products), collection page, cart, search box and results, filters, account pages (orders, addresses, returns).
- [ ] Installer-made CMS pages that hold them (shop, product, collection, cart, checkout thanks, account), found by their `extra` record so links survive a move; never updated after the owner edits them.
- [ ] Search and filters: what search looks at, which fields are filters, words that mean the same; the words that found nothing feed the report.
- [ ] Product feeds: a plain feed link in Commerce; each other format a plugin format.
- [ ] Policy pages (refunds, privacy, terms, delivery) as CMS pages from a starter text, linked in the footer and at checkout.
- [ ] Visits counted by the site itself without a cookie of another company; a tag of another company is a plugin and fires only after the visitor agreed in the cookie notice of the CMS.
- [ ] Languages and currencies: the languages are the site's; store texts are translated in the admin; fixed interface words come from the site's Gettext catalogue; currencies and rounding per store.
- [ ] Sitemap, share cards and page SEO through the events Blog uses.
- [ ] Events: `commerce:storefront:blocks`, `commerce:storefront:search`, `commerce:storefront:feeds`, `commerce:storefront:tags`, `commerce:storefront:policies`, `commerce:search:before_query`, `commerce:languages:markets`.

## Done when
- [ ] A fresh store shows its shop, product, collection and cart pages after the installer ran, in two languages and one right-to-left language.
- [ ] The owner moves and edits a shop page in the page builder; links still find it and a kit upgrade keeps the edit.
- [ ] No public page is a LiveView of the extension (a check in CI).
