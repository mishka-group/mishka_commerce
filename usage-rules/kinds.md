# Kinds: lists you add to

A kind is a contract for one more of something Commerce has a list of. You `use` it, define its callbacks, and the
store's switch, the event and the checks come with it.

| List | Status | Contract |
|---|---|---|
| `commerce:order:steps` | not yet | - |
| `commerce:order:documents` | not yet | - |
| `commerce:product_edit:kinds` | now | `MishkaCommerce.Plugin.ProductKind` |
| `commerce:collections:rules` | not yet | - |
| `commerce:shipping:rates` | not yet | - |
| `commerce:shipping:carriers` | not yet | - |
| `commerce:returns:reasons` | not yet | - |
| `commerce:returns:ways` | not yet | - |
| `commerce:segments:fields` | not yet | - |
| `commerce:discount:kinds` | not yet | - |
| `commerce:payments:providers` | not yet | - |
| `commerce:provider:methods` | not yet | - |
| `commerce:tax:services` | not yet | - |
| `commerce:payouts:exports` | not yet | - |
| `commerce:storefront:policies` | not yet | - |
| `commerce:storefront:search` | not yet | - |
| `commerce:storefront:feeds` | not yet | - |
| `commerce:storefront:tags` | not yet | - |
| `commerce:languages:markets` | now | `MishkaCommerce.Plugin.Market` |
| `commerce:languages:texts` | now | `MishkaCommerce.Plugin.Texts` |
| `commerce:reports:kinds` | not yet | - |
| `commerce:reports:splits` | not yet | - |
| `commerce:live:events` | not yet | - |
| `commerce:live:boxes` | not yet | - |
| `commerce:emails:channels` | not yet | - |
| `commerce:fields:kinds` | not yet | - |
| `commerce:fields:records` | not yet | - |
| `commerce:rules:parts` | not yet | - |
| `commerce:io:formats` | not yet | - |
| `commerce:io:sources` | not yet | - |
| `commerce:plan:meters` | not yet | - |

`commerce:discounts:kinds` and `commerce:fulfilment:carriers` are second names of `commerce:discount:kinds` and
`commerce:shipping:carriers`: one list each.

## A kind of product

For what is no parcel: a voucher, a booking, a licence, a file. Commerce sells it, takes the money and writes the receipt;
your kind says what a paid line hands out and takes it back when the money goes back.

**What is asked now** is what comes before a sale: `editor_section/1`, `needs_delivery?/1`, `tracks_stock?/1` and
`can_sell/2`. `fulfil/2`, `revoke/3`, `restore/2`, `buyer_parts/2`, `line_state/1`, `erase/2`, `export/2` and `numbers/2` are in the
contract and proved by its case; the jobs that call them come with orders (lanes 5.1 to 8.3). Write them now all the
same: the module does not compile clean without them.

`MishkaCommerce.Test.Kinds.Voucher` is a whole one to copy. It begins:

```elixir
  use MishkaCommerce.Plugin.ProductKind,
    key: "voucher",
    label: "Voucher",
    summary: "Hands out a code for each unit once it is paid."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Plugin.ProductKind.Part

  defmodule Fields do
    @moduledoc "What a voucher keeps for its product: how long a code works, and the most in one go."

    use GuardedStruct

    guardedstruct do
      field :valid_months, integer(),
        default: 12,
        derives: "validate(integer, min_len=1, max_len=60)"

      field :most_at_once, integer(),
        default: 10,
        derives: "validate(integer, min_len=1, max_len=100)"
    end
  end

  @impl true
  def editor_section(:product), do: Fields
  def editor_section(:variant), do: nil
```

and hands a line out once, whoever asks and how often:

```elixir
  @impl true
  def fulfil(line, buyer) do
    %{ref: ref} = keep(line.id, &(&1 || made(line, buyer)))
    {:ok, ref}
  end

  defp made(line, buyer) do
    codes = Enum.map(1..line.quantity, &code(line.id, &1))

    %{ref: "voucher-" <> line.id, codes: codes, taken: 0, email: buyer.email, site: line.site_id}
  end
```

- **Every call after the sale is idempotent on `line.id`.** A job runs again when it was stopped.
- `can_sell/2` gets `sold` as plain text keys in `product_data` and `variant_data`, and refuses with a sentence for the
  buyer. It is asked while a page is drawn: no write, no call to the outside.
- `fulfil/2` answers `{:ok, reference}`, `{:hold, sentence}` to wait for the store, or `{:error, sentence}` to be tried again.
- `revoke/3` takes a number of units, since a refund may be of some.
- Keep your own data in your own table with `site_id`, not in the voucher's `Agent`, which is for tests.

The case is one line, with what the kind keeps for a product:

```elixir
defmodule MishkaCommerce.Test.Kinds.VoucherTest do
  use MishkaCommerce.Test.ProductKindCase,
    plugin: MishkaCommerce.Test.Kinds.Voucher,
    product_data: %{"valid_months" => 6},
    async: true
end
```

## Exchange rates

```elixir
defmodule MyShop.BankRates do
  @moduledoc "The euro's rates of the day, from what a job of its own fetched last."

  use MishkaCommerce.Plugin.Market,
    key: "my_shop.bank_rates",
    label: "Rates of the central bank",
    summary: "Takes the rates of the day from the bank."

  @kept %{"USD" => "1.0842", "GBP" => "0.8415"}

  @impl true
  def rates("EUR", _site_id) do
    Map.new(@kept, fn {code, rate} ->
      {code, %{rate: Decimal.new(rate), at: ~U[2026-12-22 15:00:00Z]}}
    end)
  end

  def rates(_base, _site_id), do: %{}
end
```

`rates/2` is asked while a page of the shop is drawn, so answer from what a job fetched. A store's typed rate goes on when
yours fails or has no such currency. `component:` adds a part of your own under the currencies.

```elixir
defmodule MyShop.BankRatesTest do
  use MishkaCommerce.Test.MarketCase, plugin: MyShop.BankRates, base: "EUR", async: true
end
```

## Texts to translate

```elixir
defmodule MyShop.GiftTexts do
  @moduledoc "The words on the shop's gift cards, in each language."

  use MishkaCommerce.Plugin.Texts,
    key: "my_shop.gift_texts",
    label: "Gift cards",
    summary: "The words on the gift cards.",
    order: 60

  @cards [
    %{id: "birthday", name: "Birthday", written: ["en", "es"]},
    %{id: "thanks", name: "Thank you", written: ["en"]}
  ]

  @impl true
  def counts(_site_id, languages),
    do: Map.new(languages, &{&1, {length(@cards) - length(gaps(&1)), length(@cards)}})

  @impl true
  def missing(_site_id, language, limit) do
    for %{id: id, name: name} <- language |> gaps() |> Enum.take(limit),
        do: %{id: id, name: name, what: "Greeting", state: :not_started, path: nil}
  end

  defp gaps(language), do: Enum.reject(@cards, &(language in &1.written))
end
```

`counts/2` is one or two queries for each language, never one for each row. `missing/3` answers at most `limit`, the most
wanted first. `state` is `:not_started` or `:partly`, and `path` leads to where the words are written, or is `nil`.

```elixir
defmodule MyShop.GiftTextsTest do
  use MishkaCommerce.Test.TextsCase, plugin: MyShop.GiftTexts, async: true
end
```

## Your own settings in a plugin

Every kind takes `settings:`, a flat guarded_struct. The case checks that it is flat and that a field that sounds secret is
named in `secrets/0` or `not_secret/0`. **Not yet**: no page edits it and nothing keeps its values until the page of a plugin
is there (lane 7.3). Until then use a setting: [settings.md](settings.md).
