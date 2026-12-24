# Rules for building on Mishka Commerce

Read this before you write a plugin for Mishka Commerce, or any package that sells, ships or draws something in a
store. Commerce is an extension of Mishka CMS: a store is a site, and a plugin is a module of your own package that joins
one of Commerce's events. You change nothing in Commerce, and removing your package removes all it added.

The words: a **store** is a site (`site_id`). A **question** is asked before something happens and can refuse it. A
**notice** is told after it happened. A **place** is a spot on an admin page. A **kind** is a list you add to: a kind
of product, a source of rates.

| You want to | Read |
|---|---|
| stop something, or hear that it happened | [usage-rules/events.md](usage-rules/events.md) |
| draw a card, a button, a column or a filter on a page | [usage-rules/places.md](usage-rules/places.md) |
| add a kind of product or discount, a field of a segment, a rule of a collection, a way to pay, a tax service, exchange rates, texts to translate, a line of "Needs you" | [usage-rules/kinds.md](usage-rules/kinds.md) |
| take, add, round, share or write an amount of money | [usage-rules/money.md](usage-rules/money.md) |
| add a switch or a number to the store's settings, or sample rows | [usage-rules/settings.md](usage-rules/settings.md) |
| test any of it | [usage-rules/testing.md](usage-rules/testing.md) |

Every event, place and kind is marked **now** or **not yet**. "Not yet" has its name and nothing fires, draws or reads
it: a plugin on it compiles, runs, and is never called. Do not build on one.

## A plugin is one module

```elixir
defmodule MyShop.TypeFirst do
  @moduledoc "Keeps a product with no type off the site."

  use MishkaCommerce.Plugin.Question,
    on: MishkaCommerce.Events.product_before_publish(),
    key: "my_shop.type_first",
    label: "A type before it goes live",
    summary: "Refuses to publish a product that has no type."

  use Gettext, backend: MishkaCmsCore.Gettext

  @impl true
  def ask(%{product: %{type: type}}, _site_id) when type in [nil, ""],
    do: {:refuse, gettext("Say what type it is.")}

  def ask(payload, _site_id), do: {:ok, payload}
end
```

1. **`key`** starts with your package's name and a dot, and never changes: a store's switch is kept by it.
2. **`label` and `summary`** are for the store's owner. They are translated when drawn, so write them as plain texts.
3. **Your application supervises it**, as every mishka_installer plugin. That is the whole registration.
4. **Each store has a switch of its own**, on by default. Say `on_by_default: false` when a store must want it first. A
   module that is one of several switched together names the first one's key in `plugin:`.
5. `priority` says where it comes among the plugins of its event, low first (100).

## What a plugin never does

- **Never act for another store.** Every call, job and query you make carries the `site_id` you were given.
- **Never write in a question.** It is asked before the change and may be refused by the next plugin. Answer within the 2
  seconds all plugins have together: a plugin that is late, raises or answers something else **refuses**.
- **Never count on a notice to arrive.** It runs once, after commit, and is lost when the server stops. Queue a job in it
  when missing one matters, and make the job safe to run twice.
- **Never write a buyer down.** No email, name, address or payload in a log, an error, telemetry or a job's arguments:
  carry ids and read the record again.
- **Never keep a secret in the open**: name it with `secrets/0` in its settings struct.
- **Never charge, refund or email a receipt.** Commerce does each once, through mishka_pay and its own mails.
- **Never call a function without a `@doc`, or a resource with `authorize?: false`.** Use the domain `MishkaCommerce` as a
  person of the store, or its `public_` calls as a visitor.
- **Never listen to Commerce's Ash signals** or its internal hooks. They change with no word.
- **Never write a table or a form by hand** on an admin page: they are mishka_gervaz's, and `MishkaCommerceWeb.Components`
  has the rest.

## Where a rule is

Each contract's moduledoc has its fields and callbacks: `MishkaCommerce.Plugin.Question`, `MishkaCommerce.Plugin.Notice`,
`MishkaCommerce.Slot`, `MishkaCommerce.Plugin.ProductKind`, `MishkaCommerce.Plugin.Market`, `MishkaCommerce.Plugin.Texts`,
`MishkaCommerce.Plugin.DiscountKind`, `MishkaCommerce.Plugin.SegmentField`, `MishkaCommerce.Plugin.CollectionRule`, `MishkaCommerce.Plugin.PayWay`,
`MishkaCommerce.Plugin.TaxService`, `MishkaCommerce.Plugin.Need`. How a plugin is run, timed and counted is `MishkaCommerce.PluginRun`.
