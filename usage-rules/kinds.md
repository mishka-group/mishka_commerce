# Kinds: lists you add to

A kind is a contract for one more of something Commerce has a list of. You `use` it, define its callbacks, and the
store's switch, the event and the checks come with it.

| List | Status | Contract |
|---|---|---|
| `commerce:order:steps` | now | `MishkaCommerce.Plugin.FlowStep` |
| `commerce:order:documents` | now | `MishkaCommerce.Plugin.OrderDocument` |
| `commerce:product_edit:kinds` | now | `MishkaCommerce.Plugin.ProductKind` |
| `commerce:product_edit:palettes` | now | `MishkaCommerce.Plugin.Palette` |
| `commerce:collections:rules` | now | `MishkaCommerce.Plugin.CollectionRule` |
| `commerce:shipping:rates` | now | `MishkaCommerce.Plugin.Rate` |
| `commerce:shipping:carriers` | now | `MishkaCommerce.Plugin.Carrier` |
| `commerce:shipping:distances` | now | `MishkaCommerce.Plugin.Distance` |
| `commerce:returns:reasons` | not yet | - |
| `commerce:returns:ways` | not yet | - |
| `commerce:segments:fields` | now | `MishkaCommerce.Plugin.SegmentField` |
| `commerce:discount:kinds` | now | `MishkaCommerce.Plugin.DiscountKind` |
| `commerce:payments:providers` | not yet | - |
| `commerce:provider:methods` | now | `MishkaCommerce.Plugin.PayWay` |
| `commerce:tax:services` | now | `MishkaCommerce.Plugin.TaxService` |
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

- `icon:` is what its products are drawn with until a seller picks another: one of Commerce's, such as `gift`, or `hero-ticket` of the
  core's library. Without one it is a box.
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

## A kind of discount

```elixir
defmodule MishkaCommerce.Test.Kinds.SecondCheaper do
  @moduledoc """
  A kind of discount to test and to copy from: the second of the same thing costs less. It is the smallest whole
  `MishkaCommerce.Plugin.DiscountKind`, and says what a plugin's kind has to and no more.
  """

  use MishkaCommerce.Plugin.DiscountKind,
    key: "test.second_cheaper",
    label: "Second one cheaper",
    summary: "The second of the same thing costs less."

  alias __MODULE__.Fields

  defmodule Fields do
    @moduledoc "What a seller fills in: how much the second one is cheaper."
    use GuardedStruct

    guardedstruct do
      field :percent, integer(),
        enforce: true,
        derives: "validate(integer, min_len=1, max_len=100)",
        hint: "Percent off the second one"
    end
  end

  @impl true
  def fields, do: Fields

  @impl true
  def words(%{"percent" => percent}, _currency), do: "The second one #{percent}% off"

  @impl true
  def take_off(%{"percent" => percent}, lines, _currency) do
    off =
      for {%{id: id, unit_minor: unit, quantity: quantity}, _left} <- lines,
          into: %{},
          do: {id, div(unit * div(quantity, 2) * percent, 100)}

    {:ok, off}
  end
end
```

- `fields/0` is a guarded_struct of what a seller fills in, or `nil`. It is checked as the discount is saved.
- `take_off/3` gets each line that counts with what is left of it, in the smallest unit of the currency, and answers what
  comes off by the line's id. It runs at every price: pure, no query. More than what is left is cut, and one that raises
  takes nothing off.

```elixir
defmodule MishkaCommerce.Test.Kinds.SecondCheaperTest do
  use MishkaCommerce.Test.DiscountKindCase,
    plugin: MishkaCommerce.Test.Kinds.SecondCheaper,
    data: %{"percent" => 50},
    async: true
```

## A field of a segment

```elixir
defmodule MishkaCommerce.Test.Kinds.EmailAt do
  @moduledoc """
  A field of a segment to test and to copy from: whose email is at a company. It is the smallest whole
  `MishkaCommerce.Plugin.SegmentField`.
  """

  use MishkaCommerce.Plugin.SegmentField,
    key: "test.email_at",
    label: "Email at",
    summary: "Buyers whose email is at one company."

  import Ash.Expr

  @impl true
  def asks(_site_id), do: %{kind: :text, ops: [{"is at", "at"}]}

  @impl true
  def holds("at", company, _site_id) do
    ending = "@" <> String.downcase(company)
    expr(contains(email_is, ^ending))
  end
end
```

- `asks/1` says what stands beside the field: `kind` is `:number`, `:money`, `:text`, `:choice` or `:none`, and `ops` pairs the
  words with the op your `holds/3` is given.
- `holds/3` is an Ash expression over the customer, so the database finds them. Put a typed value in with `^`. One that
  raises, or is switched off, holds for nobody.

```elixir
defmodule MishkaCommerce.Test.Kinds.EmailAtTest do
  use MishkaCommerce.Test.SegmentFieldCase,
    plugin: MishkaCommerce.Test.Kinds.EmailAt,
    op: "at",
    value: "example.com",
    async: true
```

## A rule of a collection

```elixir
defmodule MishkaCommerce.Test.Kinds.Begins do
  @moduledoc """
  A rule of a collection to test and to copy from: how the name begins, in any language. It is the smallest whole
  `MishkaCommerce.Plugin.CollectionRule`.
  """

  use MishkaCommerce.Plugin.CollectionRule,
    key: "test.begins",
    label: "Begins",
    summary: "Products whose name begins with some letters."

  import Ash.Expr

  @impl true
  def asks(_site_id), do: %{kind: :text, ops: [{"with", "with"}]}

  @impl true
  def holds("with", letters, _site_id),
    do: expr(exists(texts, string_starts_with(name, ^letters)))
end
```

- `asks/1` is the one of a field of a segment. It may add an `icon` and a `note`, the sentence that explains it to the seller.
- `holds/3` is an Ash expression over `MishkaCommerce.Catalogue.Product`. The database asks it each time somebody looks, over every
  product of the store, so it should be one an index can answer. Live products alone are shown, so it need not ask for that.
- For the stock and the price ask `sold_out`, `runs_low` and `price_from`: the product keeps them, always true. Working one out over
  `variants` costs seconds in a large store.
- A number (`kind: :number`) comes to `holds/3` as an integer or a `Decimal` within the `min` and `max` of `asks/1`, from the page
  and from code alike.
- One that raises, or is switched off, fits no product, and the page of the collection says so.

```elixir
defmodule MishkaCommerce.Test.Kinds.BeginsTest do
  use MishkaCommerce.Test.CollectionRuleCase,
    plugin: MishkaCommerce.Test.Kinds.Begins,
    op: "with",
    value: "Mu",
    async: true
```

## A way to pay

```elixir
defmodule MyShop.Wallet do
  @moduledoc "The phone wallet of the shop's bank, for orders of at most 500."

  use MishkaCommerce.Plugin.PayWay,
    key: "my_shop.wallet",
    label: "Phone wallet",
    summary: "Paid with the wallet of the phone, up to 500.",
    provider: "my_bank",
    method: "wallet",
    buyer_text: "You confirm it in the app of your bank."

  @most 50_000

  @impl true
  def fits?(%{total: %{minor: minor}}, _site_id), do: minor <= @most
end
```

- It is words, a look and a limit: `icon:` and `tone:`, or `image:` for a picture of your own. A provider is drawn as its first
  way is. The provider itself is a `MishkaPay.Provider` of mishka_pay, and `provider:` is its id
  there. The way shows at the checkout once a store connected that provider.
- `by_hand: true` is for money a person of the store marks as paid. `keys:` is the guarded_struct of the provider's keys when
  it asks for more than `MishkaCommerce.Pay.Keys` has.
- `fits?/2` is optional. One that fails is not offered.

```elixir
defmodule MyShop.WalletTest do
  use MishkaCommerce.Test.PayWayCase,
    plugin: MyShop.Wallet,
    sale: %{total: %{minor: 50_001, currency: "USD"}, delivery: nil},
    async: true

  test "a bigger order pays another way", %{store: store} do
    fits = &MyShop.Wallet.fits?(%{total: %{minor: &1, currency: "USD"}}, store.site.id)

    assert fits.(50_000)
    refute fits.(50_001)
  end
end
```

## A tax service

```elixir
defmodule MyShop.FixedTax do
  @moduledoc "One rate for every order, for a shop that sells in one place alone."

  use MishkaCommerce.Plugin.TaxService,
    key: "my_shop.fixed_tax",
    label: "Fixed tax",
    summary: "Ten percent on every order.",
    on_by_default: false,
    priority: 10

  alias MishkaCommerce.Pay.TaxAnswer

  @percent 10

  @impl true
  def state(_site_id), do: :on

  @impl true
  def calculate(%{lines: lines, delivery: delivery, in_prices: in_prices} = request) do
    taxed =
      for line <- lines, do: %{reference: line.reference, tax_minor: tax(line.amount, in_prices)}

    delivery = tax(delivery, in_prices)

    TaxAnswer.builder(%{
      site_id: request.site_id,
      currency: request.currency,
      in_prices: in_prices,
      lines: taxed,
      delivery_minor: delivery,
      tax_minor: delivery + Enum.sum_by(taxed, & &1.tax_minor)
    })
  end

  @impl true
  def record(_answer, _reference), do: :ok

  defp tax(nil, _in_prices), do: 0
  defp tax(%{minor: minor}, true), do: div(minor * @percent, 100 + @percent)
  defp tax(%{minor: minor}, false), do: div(minor * @percent, 100)
end
```

- A store uses one: the first by `priority` whose `state/1` is `:on`. The others say `{:off, sentence}`, for the seller.
- `calculate/1` counts and writes nothing. It is asked with the amounts after the discounts, and answers each line under
  its `reference`. `{:error, sentence}` stops the checkout: a tax that cannot be worked out is never taken for none.
- `record/2` is told once the order is placed, and may be told again: keep it once for each reference.
- `basis/1` is optional: name what else decides the tax, and an older answer is dropped when it changes.

```elixir
defmodule MyShop.FixedTaxTest do
  use MishkaCommerce.Test.TaxServiceCase,
    plugin: MyShop.FixedTax,
    ready: {__MODULE__, :ready},
    async: true

  def ready(_store), do: :ok
end
```

`ready:` makes a new store ready for the service, a connected account for one. Without it only `state/1` is proved.

## A price for the delivery

```elixir
defmodule MyShop.ByItem do
  @moduledoc "A delivery that costs an amount for each item, up to a number of them."

  use MishkaCommerce.Plugin.Rate,
    key: "my_shop.by_item",
    label: "By the number of items",
    summary: "One amount for each item."

  alias __MODULE__.Fields

  defmodule Fields do
    @moduledoc "What a seller fills in."
    use GuardedStruct

    guardedstruct do
      field :each_minor, integer(),
        enforce: true,
        derives: "validate(integer, min_len=0)",
        hint: "For each item, in the smallest unit"

      field :most, integer(),
        default: 20,
        derives: "validate(integer, min_len=1, max_len=100)",
        hint: "The most items it takes"
    end

    @doc "The names a seller reads; without them a field shows its own name."
    def words, do: %{each_minor: %{label: "For each item"}, most: %{label: "Up to"}}
  end

  @impl true
  def fields, do: Fields

  @impl true
  def words(%{"each_minor" => each}, currency) do
    {:ok, money} = MishkaCommerce.Money.new(each, currency)
    "#{MishkaCommerce.Money.format(money)} for each item"
  end

  @impl true
  def price(%{"most" => most}, %{items: items}) when items > most, do: :none
  def price(%{"each_minor" => each}, %{items: items}), do: {:ok, each * items}
end
```

- The seller picks it for a rate of a zone and fills in `fields/0`, a guarded_struct whose form Commerce draws. The values are
  kept as a plain map with string keys. They hold no secret: a key belongs in your plugin's settings.
- `price/2` gets the cart as a `MishkaCommerce.Delivery.Request`: country, postcode, items, what they come to and their weight
  with the box. It answers a whole number of the currency's smallest unit, or `:none` for a cart it does not take.
- `weight_grams` is `nil` while one product of the cart has no weight. A price by weight answers `:none` then, and never 0. With no
  address yet `estimate` is true; one that needs more of it answers `{:needs, :postcode}` or `{:needs, :address}`.
- A request may gain fields, so match on those you read and never on the whole.
- It is asked while a buyer waits, in a process of its own with a limit. One that is slow, raises or answers anything else is
  left out for this buyer, and the other rates stay.

```elixir
defmodule MyShop.ByItemTest do
  use MishkaCommerce.Test.RateCase,
    plugin: MyShop.ByItem,
    data: %{"each_minor" => 200, "most" => 20},
    async: true
end
```

## A step orders go through

```elixir
defmodule MyShop.Picked do
  @moduledoc "The goods are off the shelf, before they are packed."

  use MishkaCommerce.Plugin.FlowStep,
    key: "my_shop.picked",
    label: "Picked",
    summary: "Adds the step Picked between Paid and Packed.",
    after: "paid",
    who: "warehouse",
    target_hours: 4,
    reached_when: "the goods are off the shelf"

  @impl true
  def ready(%{lines: lines}, _site_id) do
    if Enum.all?(lines, & &1.sku),
      do: :ok,
      else: {:refuse, "A line of this order has no SKU, so nobody can pick it."}
  end
end
```

- The step joins the flow of a store after the step `after:` names, once your plugin is on there, and never before Paid or
  after the last one. It keeps its place; the store may rename it, say who does it and how long it may take.
- `ready/2` is asked before an order reaches the step, whoever moves it, with the facts of the order
  (`MishkaCommerce.Orders.Facts`): no name, no address, no email. A step without it lets every order on.
- It has 2 seconds. One that raises, is slow or answers anything else refuses, and the order stays where it is.
- Switched off, the step leaves the flow. An order that stands on it goes on to the next step, and nothing is lost.
- Say that something outside brought the order there with `MishkaCommerce.Orders.reached/3`. What you do once it is there
  hears `commerce:order:step_done`.

```elixir
defmodule MyShop.PickedTest do
  use MishkaCommerce.Test.FlowStepCase, plugin: MyShop.Picked, async: true
end
```

## A paper of an order

```elixir
defmodule MyShop.GiftLetter do
  @moduledoc "A letter to put in the parcel of an order."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.OrderDocument,
    key: "my_shop.gift_letter",
    label: "Gift letter",
    summary: "A letter to put in the parcel.",
    icon: "gift"

  @impl true
  def of(%{id: id, test: false}, _site_id) do
    [
      %{
        title: gettext("Gift letter"),
        note: gettext("To print and put in the parcel"),
        path: "/admin/my_shop/letters/" <> id
      }
    ]
  end

  def of(_test_order, _site_id), do: []
end
```

- It stands in "Documents" on the page of the order. `of/2` is asked each time the page is read, has 2 seconds, and answers what is there
  already: make a paper that takes a while with a job.
- It gets the facts of the order (`MishkaCommerce.Orders.Facts`): no name, no address. The page behind `path` reads the order as the
  person who opens it.
- `path` is an address of this site and begins with one `/`. One that fails has no paper there, and the page says whose are missing.

```elixir
defmodule MyShop.GiftLetterTest do
  use MishkaCommerce.Test.OrderDocumentCase, plugin: MyShop.GiftLetter, async: true
end
```

## A courier with prices of its own

```elixir
defmodule MyShop.FastPost do
  @moduledoc "A courier with a price list of its own, which a real one asks its account for."

  use MishkaCommerce.Plugin.Carrier,
    key: "my_shop.fast_post",
    label: "Fast Post",
    summary: "Parcels in the whole country."

  @impl true
  def state(_site_id), do: :on

  @impl true
  def rates(%{country: "US", weight_grams: grams, currency: currency}) do
    kilos = ceil(grams / 1_000)

    {:ok,
     [
       offer("ground", "Fast Post Ground", "2 to 4 days", 500 + 100 * kilos, currency),
       offer("air", "Fast Post Air", "1 day", 1_500 + 300 * kilos, currency)
     ]}
  end

  def rates(_elsewhere), do: {:ok, []}

  defp offer(service, name, takes, minor, currency),
    do: %{service: service, name: name, takes: takes, price_minor: minor, currency: currency}
end
```

- It is asked only in a store that turned "Ask the courier for the price of each cart" on, and only for a country that is in a zone that delivers.
- Ask your account in `rates/1`, with a time limit below the 2.5 seconds a buyer waits. An answer in another currency, or one wrong
  offer, makes the whole answer wrong: nobody can say which of the others is right.
- An offer is a `MishkaCommerce.Plugin.Carrier.Offer`, with names of atoms or, as decoded JSON has them, of text. `ref` is what you call the price
  and `valid_until` how long you hold it: the order keeps both, for the label. `needs_label: false` and a `place` are for a locker.
- You are given the whole address, the size and the weight of the box and who sends it, and you write none of it down. You are asked only for a
  buyer who said a country, and only when every product has a weight. Need the postcode? Answer `{:needs, :postcode}`.
- You are asked again as the buyer presses the button. Another price than before is shown to them as a change.
- `state/1` says in one sentence why it cannot answer, for the seller. It is asked while the page of Shipping is drawn, so it
  reads what you kept and calls nobody. After half a second it counts as broken.
- Buying a label and following a parcel join this contract with the fulfilment.

```elixir
defmodule MyShop.FastPostTest do
  use MishkaCommerce.Test.CarrierCase,
    plugin: MyShop.FastPost,
    ready: {__MODULE__, :ready},
    async: true

  def ready(_store), do: :ok
end
```

## How far a buyer is

```elixir
defmodule MyShop.ByMap do
  @moduledoc "Measures by a list of postcodes, where a real one asks a map."

  use MishkaCommerce.Plugin.Distance,
    key: "my_shop.by_map",
    label: "Distances by map",
    summary: "Looks an address up on a map."

  @far %{"97214" => 2.5, "97230" => 14}

  @impl true
  def distance(%{postcode: postcode}, unit) do
    case @far do
      %{^postcode => miles} -> {:ok, if(unit == :miles, do: miles, else: miles * 1.609)}
      _nowhere_on_it -> :unknown
    end
  end
end
```

- It lets a store's own delivery go by a distance from the shop. Without one such a delivery is offered to nobody.
- Answer `:unknown` for an address you cannot find. No address is taken for near.
- It is asked while a buyer waits, under the limit of the couriers, and never for a buyer who said only a country.

```elixir
defmodule MyShop.ByMapTest do
  use MishkaCommerce.Test.PluginCase, plugin: MyShop.ByMap, async: true

  import MishkaCommerce.Test.{Delivery, World}

  alias MishkaCommerce.Test

  test "a buyer near the shop is offered the store's own delivery" do
    world =
      world()
      |> store(:kiln)
      |> person(:owner)
      |> zone(:here, ["US"])
      |> near(by: :distance, distance: 5)

    Test.plug_in(store(world), MyShop.ByMap)

    assert [{"Local delivery", 500}] =
             prices(offers(world, country: "US", postcode: "97214"))

    assert [] = prices(offers(world, country: "US", postcode: "97230"))
  end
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

## The colours of the tiles

A product with no photo is drawn as a tile, its colour with its icon (`MishkaCommerce.Catalogue.Look`). What nobody gave a
colour gets one of the palette, the same one each time, and the product editor offers the palette to press.

```elixir
defmodule MyShop.Autumn do
  @moduledoc "Gives the products of the shop the colours of the season."

  use MishkaCommerce.Plugin.Palette,
    key: "my_shop.autumn",
    label: "Autumn colours",
    summary: "Gives the products of the store the colours of the season."

  @impl true
  def colors(_site_id), do: ["#c98a6b", "#8f6b4a", "#d8c49a"]
end
```

`colors/1` is asked while a page is drawn, so it reads nothing. The first palette that is on answers, up to 24 colours. What
is no colour is left out, and the ink on each is worked out, so any colour will do.

```elixir
defmodule MyShop.AutumnTest do
  use MishkaCommerce.Test.PaletteCase, plugin: MyShop.Autumn, async: true
end
```

**To draw a product or a variant yourself**, read it with `load: [:look]` and hand the look on: `<Components.swatch look={@variant.look} />` of
`MishkaCommerceWeb.Components`. No page works out a photo or a colour.

## Your own settings in a plugin

Every kind takes `settings:`, a flat guarded_struct. The case checks that it is flat and that a field that sounds secret is
named in `secrets/0` or `not_secret/0`. **Not yet**: no page edits it and nothing keeps its values until the page of a plugin
is there (lane 7.3). Until then use a setting: [settings.md](settings.md).
