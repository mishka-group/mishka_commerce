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
| `commerce:returns:reasons` | now | `MishkaCommerce.Plugin.ReturnReason` |
| `commerce:returns:ways` | now | `MishkaCommerce.Plugin.ReturnWay` |
| `commerce:segments:fields` | now | `MishkaCommerce.Plugin.SegmentField` |
| `commerce:discount:kinds` | now | `MishkaCommerce.Plugin.DiscountKind` |
| `commerce:payments:providers` | not yet | - |
| `commerce:provider:methods` | now | `MishkaCommerce.Plugin.PayWay` |
| `commerce:tax:services` | now | `MishkaCommerce.Plugin.TaxService` |
| `commerce:payouts:exports` | not yet | - |
| `commerce:overview:needs` | now | `MishkaCommerce.Plugin.Need` |
| `commerce:storefront:policies` | now | `MishkaCommerce.Plugin.PolicyPage` |
| `commerce:storefront:search` | now | `MishkaCommerce.Plugin.SearchSource` |
| `commerce:storefront:feeds` | now | `MishkaCommerce.Plugin.Feed` |
| `commerce:storefront:tags` | now | `MishkaCommerce.Plugin.Tag` |
| `commerce:storefront:blocks` | now | `MishkaCommerce.Plugin.Block` |
| `commerce:languages:markets` | now | `MishkaCommerce.Plugin.Market` |
| `commerce:languages:texts` | now | `MishkaCommerce.Plugin.Texts` |
| `commerce:reports:kinds` | not yet | - |
| `commerce:reports:splits` | not yet | - |
| `commerce:live:events` | not yet | - |
| `commerce:live:boxes` | not yet | - |
| `commerce:emails:kinds` | now | `MishkaCommerce.Plugin.Email` |
| `commerce:emails:words` | now | `MishkaCommerce.Plugin.EmailWord` |
| `commerce:emails:channels` | now | `MishkaCommerce.Plugin.EmailChannel` |
| `commerce:fields:kinds` | now | `MishkaCommerce.Plugin.FieldKind` |
| `commerce:fields:records` | not yet | - |
| `commerce:rules:parts` | now | `MishkaCommerce.Plugin.RulePart` |
| `commerce:io:formats` | now | `MishkaCommerce.Plugin.IoFormat` |
| `commerce:io:sources` | now | `MishkaCommerce.Plugin.IoSource` |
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
  alias MishkaCommerce.Amount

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
      for {%{id: id, unit: unit, quantity: quantity}, _left} <- lines, into: %{} do
        cheaper = Money.mult!(unit, div(quantity, 2))
        {id, Amount.percent(cheaper, percent)}
      end

    {:ok, off}
  end
end
```

- `fields/0` is a guarded_struct of what a seller fills in, or `nil`. It is checked as the discount is saved.
- `take_off/3` gets each line that counts, its `unit` as a `Money`, with what is left of it, and answers what comes off by the
  line's id, as `Money` of the cart's currency. It runs at every price: pure, no query. More than what is left is cut. An amount in
  another currency or with part of a cent takes nothing off that line, and one that raises takes nothing off at all.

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

## A kind of custom field

```elixir
defmodule MyShop.Colour do
  @moduledoc "A kind of custom field of a plugin: a colour. The example of `usage-rules/kinds.md`."

  use MishkaCommerce.Plugin.FieldKind,
    key: "my_shop.colour",
    label: "Colour",
    summary: "A colour of the shop, such as #5b57d6.",
    icon: "spark"

  @impl true
  def input(_field, _site_id), do: %{as: :text, placeholder: "#5b57d6", max: 7}

  @impl true
  def cast(value, _field, _site_id) do
    if is_binary(value) and value =~ ~r/\A#[0-9a-f]{6}\z/,
      do: {:ok, value},
      else: {:error, "needs a colour such as #5b57d6"}
  end

  @impl true
  def said(value, _field, _site_id), do: String.upcase(value)
end
```

- `input/2` says how a form asks: `as` is `:text`, `:number`, `:switch`, `:date` or `:choice`, with `placeholder`, `help`, `max` and
  `choices`.
- `cast/3` runs on the server for every save, and answers a plain value: a text, a whole number, `true` or `false`. A refusal
  ends a sentence that starts with the name of the field.
- `said/3` is text for a person, never HTML.
- Switched off, the fields of the kind leave every form, page and filter, and the records keep their values.
- `sorts_as: :number` has the database compare the values as numbers.

```elixir
defmodule MyShop.ColourTest do
  use MishkaCommerce.Test.FieldKindCase,
    plugin: MyShop.Colour,
    value: "#5b57d6",
    wrong: "mauve",
    async: true
end
```

## A part of a rule

Something the "if" of a rule looks at:

```elixir
defmodule MyShop.Heavy do
  @moduledoc "How heavy an order is, for the \"if\" of a rule."

  use MishkaCommerce.Plugin.RulePart,
    part: :condition,
    key: "my_shop.heavy",
    label: "Weight of the order",
    summary: "What all of its products weigh together.",
    icon: "box"

  import Ash.Expr

  @impl true
  def asks(_site_id),
    do: %{kind: :number, min: 0, max: 1000, unit: "kg", ops: [{"is over", "over"}]}

  @impl true
  def holds("over", kilos, _site_id),
    do: expr(sum(lines, field: :weight_grams) > ^(kilos * 1000))
end
```

- `asks/1` says what stands beside it, as for a segment.
- `holds/3` is an Ash expression over the order, or over the product with `about: :product`. Put a typed value in with `^`.

```elixir
defmodule MyShop.HeavyTest do
  use MishkaCommerce.Test.RulePartCase, plugin: MyShop.Heavy, op: "over", value: 20, async: true
end
```

And something its "then" does:

```elixir
defmodule MyShop.AskColleague do
  @moduledoc "Asks a colleague to look at the order, for the \"then\" of a rule."

  use MishkaCommerce.Plugin.RulePart,
    part: :step,
    key: "my_shop.ask_colleague",
    label: "Ask a colleague",
    summary: "Writes their name into the history of the order.",
    icon: "user"

  @impl true
  def asks(_site_id), do: %{kind: :text}

  @impl true
  def run(colleague, %{order: order, context: context}, site_id) do
    opts = [tenant: site_id, authorize?: false, context: context]

    case MishkaCommerce.note_on_order(order.id, "#{colleague}, please look at it", opts) do
      {:ok, _note} -> :ok
      {:error, _error} -> {:error, "The note could not be written."}
    end
  end
end
```

- `run/3` runs in a job, after what happened is saved. It answers `:ok`, or `{:error, sentence}`: the seller reads the sentence and can
  try the run again.
- It may be asked once more for one run when the server stopped in the middle. `about.run_id` is what you do a thing once by.
- `about.context` goes to every action of Commerce you call. What a rule did is told with `by_rule`, and starts no other rule.
- Switched off, a condition holds for nothing and a step fails with a sentence.

```elixir
defmodule MyShop.AskColleagueTest do
  use MishkaCommerce.Test.RulePartCase, plugin: MyShop.AskColleague, value: "Anna", async: true
end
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

  alias MishkaCommerce.Amount

  @most 500

  @impl true
  def fits?(%{total: total}, _site_id),
    do: Amount.compare(total, Amount.of(total.currency, @most)) != :gt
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
    sale: %{total: MishkaCommerce.Amount.of("USD", "500.01"), delivery: nil},
    async: true

  alias MishkaCommerce.Amount

  test "a bigger order pays another way", %{store: store} do
    fits = &MyShop.Wallet.fits?(%{total: Amount.of("USD", &1)}, store.site.id)

    assert fits.("500.00")
    refute fits.("500.01")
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

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Pay.TaxAnswer

  @percent 10

  @impl true
  def state(_site_id), do: :on

  @impl true
  def calculate(%{lines: lines, delivery: delivery, in_prices: in_prices} = request) do
    taxed =
      for line <- lines, do: %{reference: line.reference, tax: tax(line.amount, in_prices)}

    delivery = if delivery, do: tax(delivery, in_prices)
    parts = Enum.reject([delivery | Enum.map(taxed, & &1.tax)], &is_nil/1)

    TaxAnswer.builder(%{
      site_id: request.site_id,
      currency: request.currency,
      in_prices: in_prices,
      lines: taxed,
      delivery: delivery,
      tax: Amount.total(parts, request.currency)
    })
  end

  @impl true
  def record(_answer, _reference), do: :ok

  defp tax(amount, false), do: Amount.percent(amount, @percent)

  defp tax(amount, true),
    do: amount |> Money.mult!(@percent) |> Money.div!(100 + @percent) |> Amount.round()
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
  alias MishkaCommerce.Amount

  defmodule Fields do
    @moduledoc "What a seller fills in."
    use GuardedStruct

    guardedstruct do
      field :each, integer(),
        enforce: true,
        derives: "validate(integer, min_len=0)",
        hint: "For each item, in the money of the store"

      field :most, integer(),
        default: 20,
        derives: "validate(integer, min_len=1, max_len=100)",
        hint: "The most items it takes"
    end

    @doc "The names a seller reads; without them a field shows its own name."
    def words, do: %{each: %{label: "For each item"}, most: %{label: "Up to"}}
  end

  @impl true
  def fields, do: Fields

  @impl true
  def words(%{"each" => each}, currency),
    do: "#{currency |> Amount.of(each) |> Amount.words()} for each item"

  @impl true
  def price(%{"most" => most}, %{items: items}) when items > most, do: :none

  def price(%{"each" => each}, %{items: items, currency: currency}),
    do: {:ok, Amount.of(currency, each * items)}
end
```

- The seller picks it for a rate of a zone and fills in `fields/0`, a guarded_struct whose form Commerce draws. The values are
  kept as a plain map with string keys. They hold no secret: a key belongs in your plugin's settings.
- `price/2` gets the cart as a `MishkaCommerce.Delivery.Request`: country, postcode, items, what they come to and their weight
  with the box. It answers an amount in the `currency` of the request, or `:none` for a cart it does not take.
- `weight_grams` is `nil` while one product of the cart has no weight. A price by weight answers `:none` then, and never 0. With no
  address yet `estimate` is true; one that needs more of it answers `{:needs, :postcode}` or `{:needs, :address}`.
- A request may gain fields, so match on those you read and never on the whole.
- It is asked while a buyer waits, in a process of its own with a limit. One that is slow, raises or answers anything else is
  left out for this buyer, and the other rates stay.

```elixir
defmodule MyShop.ByItemTest do
  use MishkaCommerce.Test.RateCase,
    plugin: MyShop.ByItem,
    data: %{"each" => 2, "most" => 20},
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

  alias MishkaCommerce.Amount

  @impl true
  def state(_site_id), do: :on

  @impl true
  def rates(%{country: "US", weight_grams: grams, currency: currency}) do
    kilos = ceil(grams / 1_000)

    {:ok,
     [
       offer("ground", "Fast Post Ground", "2 to 4 days", Amount.of(currency, 5 + kilos)),
       offer("air", "Fast Post Air", "1 day", Amount.of(currency, 15 + 3 * kilos))
     ]}
  end

  def rates(_elsewhere), do: {:ok, []}

  @impl true
  def label(%{reference: id, service: service, request: request}) do
    {:ok, offers} = rates(request)
    %{name: name, price: cost} = Enum.find(offers, &(&1.service == service))
    {:ok, %{ref: "label-" <> id, number: "FP" <> number(id), name: name, cost: cost}}
  end

  @impl true
  def paper(%{number: number}), do: {:ok, %{type: "application/pdf", body: "%PDF-1.4 " <> number}}

  @impl true
  def page(number), do: "https://fast-post.example/follow/" <> number

  @impl true
  def scans(%{number: number}) do
    {:ok,
     [
       %{
         key: number <> "-1",
         kind: :picked_up,
         at: ~U[2026-07-31 14:20:00Z],
         place: "Portland, OR"
       }
     ]}
  end

  defp number(id), do: id |> String.replace("-", "") |> String.slice(-12, 12) |> String.upcase()

  defp offer(service, name, takes, price),
    do: %{service: service, name: name, takes: takes, price: price}
end
```

- It is asked only in a store that turned "Ask the courier for the price of each cart" on, and only for a country that is in a zone that delivers.
- Ask your account in `rates/1`, with a time limit below the 2.5 seconds a buyer waits. An answer in another currency, or one wrong
  offer, makes the whole answer wrong: nobody can say which of the others is right.
- An offer is a `MishkaCommerce.Plugin.Carrier.Offer`, with names of atoms or, as decoded JSON has them, of text. Its `price`
  is an amount, or JSON's `%{"amount" => "9.00", "currency" => "USD"}`. `ref` is what you call the price
  and `valid_until` how long you hold it: the order keeps both, for the label. `needs_label: false` and a `place` are for a locker.
- You are given the whole address, the size and the weight of the box and who sends it, and you write none of it down. You are asked only for a
  buyer who said a country, and only when every product has a weight. Need the postcode? Answer `{:needs, :postcode}`.
- You are asked again as the buyer presses the button. Another price than before is shown to them as a change.
- `state/1` says in one sentence why it cannot answer, for the seller. It is asked while the page of Shipping is drawn, so it
  reads what you kept and calls nobody. After half a second it counts as broken.
- `label/1` and what stands under it are for a parcel somebody packed. Leave out what your courier does not do: a person types the number, prints
  the label at the courier or calls them. `label/1` is given the id of the parcel as `reference`, and answers the same label when it is asked for that one
  again, since the store may never have read the first answer.
- `scans/1` is asked every few hours. A courier that calls you does better: prove that the call is theirs, and hand the scans to
  `MishkaCommerce.Delivery.Tracking.heard(site_id, "my_shop.fast_post", number, scans)`. A scan that comes twice or late changes nothing twice.
- No address, no name and no number of a parcel belongs into a log or an error of yours.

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

    assert [{"Local delivery", "5.00"}] =
             prices(offers(world, country: "US", postcode: "97214"))

    assert [] = prices(offers(world, country: "US", postcode: "97230"))
  end
end
```

## A page of rules

For a policy the four of Commerce (refunds, privacy, terms, delivery) do not cover. The Storefront page offers it, the seller
starts it from your text as a draft, and the shop links it where `links:` says once it is live: `"product"`, `"cart"`,
`"checkout"`, `"footer"`.

```elixir
defmodule MyShop.CookiePolicy do
  @moduledoc "The page that says what the shop keeps in a browser."

  use MishkaCommerce.Plugin.PolicyPage,
    key: "my_shop.cookies",
    label: "Cookies",
    summary: "What the shop keeps in a browser.",
    slug: "cookies",
    links: ["footer"]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized

  @impl true
  def text(%{name: name}) do
    text = gettext_noop("{$store} keeps your cart, and nothing else.")
    [%{title: gettext("What we keep"), text: Localized.plain("default", text, store: name)}]
  end
end
```

A page that has to name who sells declares `seller: true`, and `text/1` is given `seller`, the lines to write there. Without it you
get none. Who may not open the settings of the store reads a line that says so, and cannot publish the page.

`text/1` is asked in the language of the shop and answers a list of a `title` and a `text`. Write them in English with `gettext`, as
above, and bring no other language: whoever runs the site translates them in its catalogue
(`mix mishka_cms_core.gettext.collect`), and until then they are in English. `Localized.plain/3` leaves out the marks a message
gets on a page, since this text is kept. The page is the seller's from then on: no upgrade of your plugin writes it again.

```elixir
defmodule MyShop.CookiePolicyTest do
  use MishkaCommerce.Test.PolicyPageCase, plugin: MyShop.CookiePolicy, async: true

  alias MishkaCommerce.Storefront.Policies

  test "the store that has it is offered the page", %{store: store, other: other} do
    assert "cookies" in slugs(store)
    refute "cookies" in slugs(other)
  end

  defp slugs(%{site: site}), do: Enum.map(Policies.kinds(site.id), & &1.slug)
end
```

## A search of your own

```elixir
defmodule MyShop.FastSearch do
  @moduledoc "Answers who looks for a present with the products whose type is Gift."

  use MishkaCommerce.Plugin.SearchSource,
    key: "my_shop.fast_search",
    label: "Gift search",
    summary: "Shows your gifts to who looks for a present."

  require Ash.Query

  alias MishkaCommerce.Catalogue.Product

  @impl true
  def search(%{words: "present", limit: limit}, site_id) do
    gifts =
      Product
      |> Ash.Query.for_read(:public_read, %{}, tenant: site_id)
      |> Ash.Query.filter(type == "Gift")
      |> Ash.Query.select([:id])
      |> Ash.Query.limit(limit)
      |> Ash.read!()

    {:ok, Enum.map(gifts, & &1.id)}
  end

  def search(_asked, _site_id), do: :pass
end
```

Answer `{:ok, ids}`, the best first, or `:pass` to leave this search to Commerce. Commerce reads the ids again as the visitor, so
a draft or a product of another store you answer never shows, and its filters and sort still work. It does not wait long: a
search that fails or is slow is passed over. `tags` cannot be filtered on, by
anybody: the search of Commerce looks at them already.

```elixir
defmodule MyShop.FastSearchTest do
  use MishkaCommerce.Test.SearchSourceCase, plugin: MyShop.FastSearch, async: true

  import MishkaCommerce.Test.{Catalogue, Storefront, World}

  test "a buyer finds what it answers, and never a draft it answered" do
    world =
      world()
      |> store(:kiln)
      |> plug_in(MyShop.FastSearch)
      |> live(:mug, type: "Gift")
      |> live(:bowl)
      |> draft(:secret, type: "Gift")

    assert sees(world, "q=present") == [:mug]
    assert sees(world, "q=bowl") == [:bowl]
  end
end
```

## A product feed

```elixir
defmodule MyShop.PriceList do
  @moduledoc "Every product with its barcode and price, a line each."

  use MishkaCommerce.Plugin.Feed,
    key: "my_shop.price_list",
    label: "Price list",
    summary: "Every product with its price, a line each.",
    extension: "csv",
    content_type: "text/csv"

  @impl true
  def open(store), do: ["barcode,price ", store.currency, "\n"]

  @impl true
  def entry(%{barcode: nil}), do: {:skip, :no_barcode}
  def entry(%{price: nil}), do: {:skip, :no_price}
  def entry(thing), do: {:ok, [cell(thing.barcode), ",", thing.price, "\n"]}

  defp cell(text), do: [?", String.replace(text, "\"", "\"\""), ?"]
end
```

It is at `/commerce/feed/my_shop.price_list`, built ahead each hour and after a change, in parts, so a request never reads the
products. `entry/1` gets a `MishkaCommerce.Storefront.Thing`: one variant a visitor may buy, with its price already worked out.
Never work out a price. `{:skip, reason}` leaves it out, and the Storefront page counts the reasons. `open/1` and `close/1` write
what stands before and after.

```elixir
defmodule MyShop.PriceListTest do
  use MishkaCommerce.Test.FeedCase, plugin: MyShop.PriceList, async: true

  import MishkaCommerce.Test.{Catalogue, Storefront, World}

  alias MishkaCommerce.Storefront.Feeds

  test "a product with no barcode is counted as left out" do
    world =
      world()
      |> store(:kiln)
      |> plug_in(MyShop.PriceList)
      |> shop_pages()
      |> live(:mug, variants: [%{price: "28.00", barcode: "4006381333931"}])
      |> live(:bowl)

    [{_plugin, feed}] = for {MyShop.PriceList, _feed} = one <- Feeds.all(site_id(world)), do: one

    MishkaCommerce.build_feed_now!(feed, tenant: site_id(world), authorize?: false)
    assert %{failure: 0} = AshOban.Test.schedule_and_run_triggers({feed.__struct__, :build})

    assert {:ok, %{body: body}} = Feeds.file(site_id(world), "my_shop.price_list")
    assert Enum.join(body) == "barcode,price USD\n\"4006381333931\",28.00\n"

    assert %{count: 1, left_out: %{"no_barcode" => 1}} =
             Ash.reload!(feed, tenant: site_id(world), authorize?: false)
  end
end
```

## A format of files

```elixir
defmodule MyShop.TabFile do
  @moduledoc "One line a row, a tab between the cells."

  use MishkaCommerce.Plugin.IoFormat,
    key: "my_shop.tab_file",
    label: "Text with tabs",
    summary: "One line a row, a tab between the cells.",
    extension: "tsv",
    content_type: "text/tab-separated-values"

  @impl true
  def open(columns), do: line(columns)

  @impl true
  def row(_columns, cells, _index), do: line(cells)

  defp line(cells), do: [Enum.map_intersperse(cells, "\t", &cell/1), "\n"]

  defp cell(text), do: text |> to_string() |> String.replace(~r/\s+/u, " ")
end
```

It is offered on the form of every list, beside CSV and JSON. The rows come in parts, each in a call that may run on another server, so keep
nothing between two calls. A cell is a text, a whole number or nil. **Make a text safe in your format**: a spreadsheet runs one that starts with
`=`. With `read/1` a file can be brought in too: it answers a stream of `{line, %{"price" => "28.00"}}`, and `{line, {:wrong, sentence}}` for a row
it cannot read.

```elixir
defmodule MyShop.TabFileTest do
  use MishkaCommerce.Test.IoFormatCase, plugin: MyShop.TabFile, async: true
end
```

## A source of rows

```elixir
defmodule MyShop.Warehouse do
  @moduledoc "The stock as another system counted it."

  use MishkaCommerce.Plugin.IoSource,
    key: "my_shop.warehouse",
    label: "Our warehouse",
    summary: "The stock as the warehouse counted it last."

  @impl true
  def lists, do: ["stock"]

  @impl true
  def fetch("stock", _site_id), do: {:ok, "csv", ["sku,on_shelf\r\n", "MUG-1,12\r\n"]}
end
```

It is a choice of "From" on the form of each list it names. Commerce keeps the file before it reads the first row, so a try and the real run read
the same. The columns are those an export of the list has. Reach another server only through `MishkaCmsCore.Runtime.SafeFetch`.

```elixir
defmodule MyShop.WarehouseTest do
  use MishkaCommerce.Test.IoSourceCase, plugin: MyShop.Warehouse, async: true

  import MishkaCommerce.Test.{Catalogue, Io, Stock, World}

  test "the stock is what the warehouse counted" do
    world =
      world()
      |> store(:kiln)
      |> plug_in(MyShop.Warehouse)
      |> person(:owner)
      |> live(:mug, variants: [%{price: "28.00", sku: "MUG-1"}])
      |> stocked(:mug, 5)

    asked = %{task: :import, list: "stock", source: "my_shop.warehouse", find_by: "sku"}
    run = MishkaCommerce.start_run!(asked, as(world)) |> work(world)

    assert %{state: :done, updated: 1, wrong: 0} = run
    assert %{on_shelf: 12} = shelf(world, :mug)
  end
end
```

## A tag of another company

```elixir
defmodule MyShop.Analytics do
  @moduledoc "Counts the visits of the product pages with a service of its own."

  use MishkaCommerce.Plugin.Tag,
    key: "my_shop.analytics",
    label: "Analytics tag",
    summary: "Counts the visits of your products.",
    purpose: "analytics"

  @impl true
  def script(%{kind: "commerce:product", site_id: site_id}),
    do: %{src: "https://stats.example.com/tag.js", data: %{"store" => site_id}}

  def script(_page), do: nil
end
```

`purpose:` is `"analytics"` or `"marketing"`. The tag loads only for a visitor who agreed to that purpose; the CMS has no cookie
notice yet, so none loads today. `script/1` gets the kind of page and its record's id, never who the visitor is.

```elixir
defmodule MyShop.AnalyticsTest do
  use MishkaCommerce.Test.TagCase, plugin: MyShop.Analytics, async: true

  alias MishkaCommerce.Storefront.Tags

  test "it loads for who agreed to be counted, and for nobody else", %{store: store, other: other} do
    page = %{kind: "commerce:product", id: nil}

    assert [%{src: "https://stats.example.com/tag.js"}] =
             Tags.allowed(store.site.id, page, ["analytics"])

    assert [] = Tags.allowed(store.site.id, page, ["marketing"])
    assert [] = Tags.allowed(store.site.id, page, nil)
    assert [] = Tags.allowed(other.site.id, page, ["analytics"])
  end
end
```

## A block for the page builder

```elixir
defmodule MyShop.SizeGuide do
  @moduledoc "Says how to find the right size, on any page."

  use MishkaCommerce.Plugin.Block,
    key: "my_shop.size_guide",
    label: "Size guide",
    summary: "Says how to find the right size.",
    icon: "layers",
    component: "my-shop-size-guide"

  @impl true
  def source do
    %{
      attrs: [
        %{
          name: "text",
          type: "string",
          default: "Measure around your chest.",
          doc: "What it says."
        }
      ],
      template: ~S|<p class="text-body dark:text-body-dark">{@text}</p>|
    }
  end
end
```

`component:` starts with the name of your app and never with `commerce-`. `source/0` is a component of the CMS: `attrs` are what
the page builder lets a seller change. A store that switches your plugin on finds the block on its Storefront page. Off, it draws
nothing on the pages it is on, and is back with the switch. A block asks Commerce for data and never works out a price or a rule.

```elixir
defmodule MyShop.SizeGuideTest do
  use MishkaCommerce.Test.BlockCase, plugin: MyShop.SizeGuide, async: false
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

## Something that waits

```elixir
defmodule MyShop.LateCouriers do
  @moduledoc "Says when a courier did not come for the parcels."

  use MishkaCommerce.Plugin.Need,
    key: "my_shop.late_couriers",
    label: "Late couriers",
    summary: "Says when a courier did not come for the parcels.",
    permissions: ["admin:dashboard:commerce:delivery"]

  @impl true
  def lines(user) do
    [
      %{
        id: "late",
        title: "A courier did not come",
        count: late(user.site_id),
        detail: "Your parcels still wait at the door.",
        icon: "truck",
        tone: :warn,
        priority: 30,
        link: "/admin/dashboard/my_shop/couriers"
      }
    ]
  end

  defp late(_site_id), do: 1
end
```

`lines/1` is given the person: answer for the store of their `site_id`, or for every one when it is nil. A line with a `count` of
0 is not shown, so answer all of yours always. `tone` is `:bad`, `:warn` or `:info`, a low `priority` stands first, and `link` is a
path of the admin that settles it. The same line shows on the Overview and in the bell, which every admin page asks: make it one
grouped read. Your title and detail are shown as they are, so translate them yourself.

```elixir
defmodule MyShop.LateCouriersTest do
  use MishkaCommerce.Test.NeedCase, plugin: MyShop.LateCouriers, async: true
end
```

## A reason to send something back

```elixir
defmodule MyShop.TooLoud do
  @moduledoc "A reason to send headphones back, in the first week."

  use MishkaCommerce.Plugin.ReturnReason,
    key: "my_shop.too_loud",
    label: "It is too loud",
    summary: "For headphones and speakers, in the first week.",
    icon: "bell",
    tone: :warn

  @impl true
  def refuse(%{days: days}, _site_id) when is_integer(days) and days > 7,
    do: "Too loud can be said in the first week."

  def refuse(_line, _site_id), do: nil
end
```

A buyer picks one reason for what they send back. With `faulty: true` the store is at fault: what comes back is written off, the
store pays the way back, and the buyer gets the postage of the first parcel too. `refuse/2` is asked for each line a buyer sends back
and says no in a sentence they read. A person of the store is never refused. `days` counts from the delivery. A store may call your
reason something else, give it another icon and colour, or hide it.

```elixir
defmodule MyShop.TooLoudTest do
  use MishkaCommerce.Test.ReturnKindCase, plugin: MyShop.TooLoud, async: true
end
```

## A way it comes back

```elixir
defmodule MyShop.DropOff do
  @moduledoc "The buyer leaves it in a box near them."

  use MishkaCommerce.Plugin.ReturnWay,
    key: "my_shop.drop_off",
    label: "Drop it at a pickup box",
    summary: "The buyer leaves it in a box near them.",
    buyer_text: "Leave it in any of our boxes. You need no label.",
    icon: "box"

  @impl true
  def offered?(_site_id), do: true
end
```

`buyer_text` is what the buyer does once the store said yes. With `comes_back: false` nothing travels, and the return goes from the
yes straight to the money. `labelled: true` says that a parcel is sent, so a store may take its postage off the refund. `offered?/1`
says whether the store has it now.

```elixir
defmodule MyShop.DropOffTest do
  use MishkaCommerce.Test.ReturnKindCase, plugin: MyShop.DropOff, async: true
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

## An email of your own

```elixir
defmodule MyShop.HowDoYouLikeIt do
  @moduledoc "Asks a buyer how they like what they bought, a while after it arrived."

  use MishkaCommerce.Plugin.Email,
    key: "my_shop.review",
    label: "How do you like it?",
    summary: "Seven days after delivery",
    icon: "star",
    group: "buyers",
    button: "Write a review",
    advert: true

  @impl true
  def words do
    %{
      heading: "How do you like it, {name}?",
      text: "Two minutes of your time help the next buyer a lot."
    }
  end
end
```

- It is a row of the page Emails, switched, worded and tried out like Commerce's own. What `words/0` and `button` say is English and
  nothing else: each is a key of the site, translated on the CMS page Translations. What the seller writes on the page Emails wins over both.
- Whoever knows the moment has it sent, as often as they like. It goes once for each `once`, in the language of its reader:
  `MishkaCommerce.Mail.post(site_id, "my_shop.review", %{once: order.id, order_id: order.id, link: address})`.
- `advert: true` is for anything the buyer did not need: it goes only to a customer who said yes, with a link that stops it in one press. Say it
  honestly, since the store answers for it. `needed: true` asks the seller once more before it is switched off.

```elixir
defmodule MyShop.HowDoYouLikeItTest do
  use MishkaCommerce.Test.EmailCase, plugin: MyShop.HowDoYouLikeIt, async: true
end
```

## A word in the text of an email

```elixir
defmodule MyShop.Points do
  @moduledoc "The loyalty points of the buyer, as a word in the text of an email."

  use MishkaCommerce.Plugin.EmailWord,
    key: "my_shop.points",
    label: "Loyalty points",
    summary: "How many points the buyer has.",
    word: "points",
    example: "120",
    emails: ["confirm"]

  @impl true
  def value(%{customer_id: nil}, _site_id), do: {:ok, "0"}
  def value(_known, _site_id), do: {:ok, MishkaCmsCore.Localized.number(1200)}
end
```

- The seller writes `{points}`. A text with a word the email does not know is not saved, so a word that leaves with your plugin is taken out of
  the text that had it, with the blank before it.
- `value/2` runs in the language of the email, in its job. It answers text and never HTML. One that fails is asked again later, and the email
  waits for it.

```elixir
defmodule MyShop.PointsTest do
  use MishkaCommerce.Test.EmailWordCase, plugin: MyShop.Points, async: true
end
```

## Another way than by email

```elixir
defmodule MyShop.Texting do
  @moduledoc "Tells a buyer on the phone that a parcel left. The gateway of a test is the process that `told_to/1` names."

  use MishkaCommerce.Plugin.EmailChannel,
    key: "my_shop.sms",
    label: "SMS",
    summary: "A short message to the phone of the order.",
    icon: "phone"

  @impl true
  def takes?(message, _site_id), do: message.phone != nil and message.email == "shipped"

  @impl true
  def send(%{phone: "+1 555 0199"}, _site_id), do: {:refused, "The number does not exist."}
  def send(%{phone: "+1 555 0198"}, _site_id), do: {:error, "The gateway did not answer."}

  def send(message, _site_id) do
    Kernel.send(self(), {:texted, message})
    {:ok, "sms-" <> message.id}
  end
end
```

- Each message is sent by a job of its own beside the email. Hand the gateway `message.id`, the same at each try, so nobody is told twice.
- `{:error, sentence}` is tried again, `{:refused, sentence}` is final. Both are read by the seller in "What was sent": write no phone and no name in them.
- An advert comes only for a customer who said yes to text messages. A test order never comes.
- A provider that says later what became of an email (it came back, it was opened) is written in with `MishkaCommerce.Mail.heard/3`.

```elixir
defmodule MyShop.TextingTest do
  use MishkaCommerce.Test.EmailChannelCase, plugin: MyShop.Texting, async: true
end
```

## Your own settings in a plugin

Every kind takes `settings:`, a flat guarded_struct. A store fills it in on the page of your plugin, and
`MishkaCommerce.Plugins.settings/2` reads it: [settings.md](settings.md#the-settings-of-your-own-plugin). The case checks that it is flat and
that a field that sounds secret is named in `secrets/0` or `not_secret/0`.
