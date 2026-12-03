Page: Languages and currencies: the languages of the site and the currencies of the store
---
Part of #7, in the plan #1. What every page shares (menu, live updates, forms, states, plugin points): #3.

## What it is for
The store owner sees in which languages the shop speaks, how much of each is translated, and which texts are missing, and opens a product to write them. They set the one currency the store charges in and the other currencies a visitor may see prices in. It replaces the "languages" and "markets" settings of the shop platforms people know, using the languages of the CMS site instead of a list of its own.

## Where it sits
- Menu: "Languages and currencies" under "Storefront" (#38).
- Route: `/admin/dashboard/commerce/languages`.
- Breadcrumb: "Commerce" (#23), "Storefront" (#38), then "Languages and currencies".
- Opens from it: a missing text row opens #31 for that product; "Also in each language" opens #54, #38 and #29.
- Opens it: the menu, #38, the phone page #68.
- Permission: `admin:dashboard:commerce:storefront`.

## What it holds
1. Store pick (`<storepick/>` of #3) for a master in All stores.
2. Four tiles: Languages (count, with their names), Products in <the first language that is not main> (percent complete, with "N of M complete"; amber under 100%), Charged in (the currency code, "one currency for each store"), Also shown in (count of currencies switched on, with their codes, or "no other currency").
3. Card "Languages of <store>": a line that the languages are those of the site in the CMS and a visitor gets the one of the address, with an example address. One card for each language, the main one first: code, name, "Right to left" when it is, "addresses without a prefix" for the main language or "addresses start with /<code>", a "Main" badge, and four bars with a percent: Products, Collections, Emails, Shop pages (amber under 100%). Buttons: "N products to translate" or "Everything is translated" (shows that language in the next card), "Make it main" (not on the main one and not on one added a moment ago), "Remove" (only on a language added on this page).
4. Card "Texts that are missing": a switch of the languages, a count ("N products in <language>. Press one to write its texts."), and up to 8 rows: product name, what is missing ("Name and description" or "Description"), a pill ("Not started" or "Partly"). A row opens #31. Empty: a check and "Every product has its name and description in this language." A note: a missing text is shown in the main language, and Import / Export gives a file a translator can fill.
5. Card "Two kinds of text", with a button "For developers": "Your texts" (products, collections, shop pages, changed emails; kept with the store, translated here, live at once) and "Fixed texts" (buttons, the cart, the checkout, the first wording of the emails; the count of texts in the Gettext catalog of the site, compiled into the release). One bar for each language with "All N texts" or "N of M not in the catalog". A note: a fixed text not in the catalog shows in English, and is changed in the catalog of the site, not here.
6. Card "Addresses keep their script": for each language the address of one product, made from its name in that language, in the letters of that language.
7. Card "Money", with "Show a currency": the charged currency with a sample price, then one row for each shown currency (code, the converted sample price, the share of visitors who use it, the rate "1 <store currency> = N <code>", a switch). With the daily rates off, the rate says ", set by hand <ago>" for a typed rate or ", the last rate of the provider" when none is typed, and each row has a link "Set the rate by hand" (or "Change the rate" once typed). Three switches below, and the slot `commerce:languages:markets`.
8. Card "Who sees what": Language (from the address, then the browser), Currency shown (from the country of the visitor), Can be changed (by the visitor, in the footer of the shop), Remembered (for the signed-in buyer, with the account).
9. Card "Also in each language": Emails (#54), Shop pages (#38), Products (#29), each a link.

## Tabs and filters
- The language switch of card 4 picks the language of the missing list; it starts on the first language that is not main. It shows codes when the store has more than three languages.
- Import / Export (`<io/>`) is import and export of translations: rows are products times languages, columns "Product id", "Field" and one column a language, matched by "Product id and field".

## Forms
**Add a language** (standard form in a drawer; submit "Add"). Sub: "It is turned on for the shop of <store>. Pages show the main language until the texts are there."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Language of the site | select | yes | The languages of the CMS site that the store does not have yet. Help: a new one is added in the CMS first. |
| Start from | select | no | "Empty texts, shown in the main language" (default) or "A file from a translator, with Import / Export". |
Save turns the language on for the store. Toast: "<language> is added. N products wait for their texts." with Undo. When every language of the site is on, the button only says "Every language of the site is on already."

**Show a currency** (standard form in a drawer; submit "Show it"). Sub: "Visitors see the prices in it. The order is still charged in <currency>."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| Currency | select | yes | The currencies not shown yet. When none is left the form only says so. |
Save shows prices in it. Toast: "Visitors can see prices in <code> now." with Undo.

**Set the rate by hand** (standard form in a drawer; submit "Save the rate"; only while "Take the rates from the provider each day" is off). Sub: "For <code> in <store>. Visitors see prices in <code> at this rate; the order is still charged in <store currency>."
| Field | Kind | Required | Rule or help |
| --- | --- | --- | --- |
| 1 <store currency> is | number, unit the shown currency | yes | From 0.0001 to 1,000,000, up to four decimals; opens on the rate in use. Help: "The last rate of the provider was 1 <store currency> = N <code>." 0 or less: "A rate is more than 0." More than three times above or below that rate: "That is far from the last rate of the provider (N <code>). Check the number, it is more than three times off." |
Save keeps the rate and when it was set as a setting of the store for that currency, and shown prices use it. Toast: "Prices in <code> use 1 <store currency> = N <code> now, set by hand." with Undo.

**Switches** (store settings, toast with Undo):
| Switch | Default | What it does |
| --- | --- | --- |
| Round the shown prices | on | A neat price instead of odd cents. |
| Take the rates from the provider each day | on | "Off means you type the rates yourself." While on, the provider rate is used and a typed rate waits. |
| Say which currency is charged | on | "You pay in <currency>" next to the total in the cart and at the checkout. |
| (one switch a shown currency) | on | Off: prices are no longer shown in it. |

## Actions
- Make it main: confirm "Make <language> the main language?" ("Addresses without a prefix show <language>, and <old main> moves to /<code>. Old addresses are redirected, so links and search results keep working."). Toast with Undo.
- Remove: confirm "Remove <language>?" ("The shop pages in <language> go away and their addresses lead to the <main> pages. Texts written in <language> are kept, in case you add it again."). Toast with Undo.
- Set the rate by hand / Change the rate: opens the rate form for that currency.
- "N products to translate": picks that language in card 4 with a short info toast.
- For developers: a drawer "Fixed texts and Gettext": where they come from (the Gettext backend of the site, set in `gettext_backend` of `mishka_cms_core`, used by Commerce, Mishka Pay and the admin tables), and three steps to add one (`mix setup` collects the texts, translate the `.po` file of each language in `priv/gettext` of the site, build and deploy). A plugin brings its texts the same way or names its own backend.
- All need `admin:dashboard:commerce:storefront`.

## States
- Loading: skeleton tiles and cards.
- A language just added: all bars at 0% and every product in the missing list.
- Nothing missing: the green line of card 4.
- Pills: Not started (red), Partly (amber).
- Error: a failed save leaves the switch as it was and shows a toast with the reason.
- Store admin: their store only.
- All stores: the master picks the store first; each store keeps its own currency.

## Live
None of the topics of #3. A product saved in #31 changes the bars and the missing list the next time the page loads.

## Rules
1. The languages of a store are a subset of the languages of its CMS site (`MishkaCmsCore.Runtime.Languages.site/1`).
2. The main language has addresses without a prefix; every other starts with `/<code>`.
3. A missing text is shown in the main language, so a page is never empty.
4. Making another language main redirects the old addresses.
5. Removing a language keeps its texts.
6. A store charges in one currency. A shown currency changes only what a visitor sees; the order, refunds and payouts stay in the store currency.
7. With the daily rates off, a shown price uses the rate typed for that currency, or the last rate of the provider when none is typed. A typed rate is 0.0001 to 1,000,000 with up to four decimals, and at most three times off the last provider rate either way.
8. Rounding of a shown price: with decimals it rounds up to the next whole unit minus 0.01; without decimals it rounds up to the next 10.
9. A product address is made from its name in each language, in that language's letters.
10. Fixed texts come from the Gettext catalog of the site and change only with a release.

## Data
- Reads: the site languages from `MishkaCmsCore.Runtime.Languages`; `Product`, `Collection`, `EmailTemplate` and the shop pages per language (rows sharing `language_group_id`); `StoreProfile` (main language, added languages, shown currencies, switches); rates from the provider through `mishka_pay`; the share of visitors of each currency (see Open below).
- Writes: `StoreProfile` through `Settings.define/3` keys, among them one typed rate per currency (rate and when it was set).
- Aggregates: one count of complete and partly translated products per language; the language count is the shared number #35, #38, #54 and #55 also show.

## How to build it
- Shape: custom settings page; the languages and currencies are gervaz tables in card form; rates and rounding open in a drawer form.
- Reads by `assign_async`: languages and bars, the missing list (limit 8), the currencies.
- About four queries: settings, one grouped translation count, the missing list, the shown rates.
- Plugin point `commerce:languages:markets`: a plugin adds prices of its own for a market (such as a price list for one country); it gets `%{site_id, currency, markets}` and returns the list.
- Import and export of translations run as Oban jobs for a big catalogue, listed in Activity.
- Tests: add and remove a language, texts kept after remove, make main with redirects, fallback to the main language, missing list per language, a right to left language, rounding with and without decimals, a typed rate in its limits and refused three times off, a typed rate used only while daily rates are off, the order always charged in the store currency, a master picks a store.

## Depends on
- Stage #7; the core languages of the site (#20 when a part is missing).
- Pages: #31, #38, #54, #29, #68.

## Decisions taken in the design
- Languages come from the CMS site; Commerce keeps no list of its own.
- One charged currency for each store; others are only shown.
- The missing list shows 8 products.
- Shown prices are rounded by default.
- Rates come from the provider each day by default.
- Open: Collections, Emails and Shop pages bars use fixed percents in the page; they must be counted like Products.
- With "Take the rates from the provider each day" off, each shown currency gets a rate typed by hand, kept per currency with when it was set; a currency without one keeps the last rate of the provider.
- Open: the list of currencies that can be shown is short and fixed; say where it comes from.
- Open: the share of visitors for each currency is a fixed number in the page; it should come from the visits the site counts (#7).

## Done when
- [ ] A language added here shows on the shop with the main language as fallback.
- [ ] The missing list per language matches the products without texts, and a row opens the editor.
- [ ] Making a language main moves the addresses and old ones redirect.
- [ ] With daily rates off, a typed rate shows on its row with "set by hand" and changes the shown prices; Undo brings back the old rate.
- [ ] A shown currency changes the prices a visitor sees and not the money charged.
- [ ] Import / Export of translations gives a file and reads it back.
- [ ] A right to left language shows its texts right to left.

<!-- design-pictures:start -->
<!-- design-pictures:end -->
