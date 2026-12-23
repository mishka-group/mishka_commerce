# Store, settings, languages and currencies: for an agent who changes it

What a site is as a store, its rules, its languages and the currencies it shows; the pages Settings, Languages and
currencies, and the Overview's empty state. Code: `lib/mishka_commerce/store/`, with `settings.ex`, `money.ex`, `permissions.ex`
and `provision.ex` beside it. Decisions: ADR 0004, 0009, 0010, 0025. Current.

## Where a value lives

| It is | It lives in |
|---|---|
| a fact of the store: name, currency, state, time zone, legal details | `Store.StoreProfile`, one row a store |
| a switch or a number | a setting: `Settings.define/3` in the area's `settings/0` |
| a plugin's switch or its settings | the setting `commerce.plugin.<key>…`, through `Plugins.switch/4` |
| a currency visitors may read prices in | `Store.ShownCurrency` |
| a list's saved view | `Store.SavedView` |

## What others call

| Call | Promise |
|---|---|
| `Settings.get/2` | the store's value or its default, from a cache: no query |
| `Settings.put/4` | checks the actor's permission, the limits, and writes a line in "Last changes" |
| `Store.Helpers.Rates.of/1`, then `show/3` or `convert/3` | the only reader of exchange rates. `show/3` is for a visitor and may round; `convert/3` is for sums and never does |
| `Store.Helpers.ShopLanguages.shown/1` | the languages of the shop. The languages themselves are the site's |
| `Store.Helpers.ShopLanguages.to_read/2` | the languages whose texts stand in for each other when a buyer reads, in order. Whatever a buyer reads takes the first text there is |
| `Store.Mailboxes.quiet?/2`, `key/2` | whether an address may be written to, and the key of its stop link. Asked as each email leaves |
| `Money` | an integer in minor units with its currency; `parse/3`, `format/2`, `allocate/2` for a split with no cent lost |

## What must stay true

- **An amount column has the type `MishkaCommerce.Amount`**: that is how the store's currency becomes fixed once an amount
  exists (`Validations.NoAmounts.columns/0`), and a test holds it against the columns of the database.
- **A rate** has 8 decimals, is above 0, and one that is over three times off the provider's is refused.
- **A form two people may have open** has the fragment `EditedByPeople` and `on_error &Meanwhile.on_error/2`.
- **A secret** is named by its struct (`Helpers.Secret.names/1`), sealed by `Changes.SealSecrets` and never sent back to a
  browser. The contract is in the moduledoc of `FieldTypes.StructFields`.
- **Pausing asks first and tells after**, and drops the sidebar's kept note (`StoreProfile.sidebar/3`).
- **A resource in `MishkaCommerce.EventLog`** has a sentence for each action and its area in
  `Store.Helpers.ChangeWords`, or `SalesWords`; a plugin's defines `MishkaCommerce.Store.Told`.

A card, a tile, a rule or a bar of texts of your own area: [admin-pages.md](admin-pages.md), "Settings: a card, a tile, a
switch".

## Traps already met

- A setting saved in an async test is not in the cache after: use `setting/3` of the test kit.
- `guarded_struct`'s `builder` makes atoms of the keys of a map field, so `Rates` is built with `struct!/2`.
- An amount hidden by a field policy cannot be named in an Ash filter: `Validations.NoAmounts` asks the table and answers
  yes or no.
- A tile worked out in a template from the store's rows goes stale: give it an assign that changes.
