# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Hooks.Asked do
  @moduledoc """
  A question's plugin that does what the payload's `:do` says, so one module shows each way a plugin
  answers. When it fails it takes the payload with it, as a careless plugin does.
  """

  use MishkaCommerce.Plugin.Question,
    on: MishkaCommerce.Events.cart_before_add(),
    key: "test.asked",
    label: "The asked plugin",
    summary: "Answers as the payload says.",
    priority: 10

  @impl true
  def ask(%{do: :refuse}, _site_id), do: {:refuse, "We do not sell this today."}
  def ask(%{do: {:answer, answer}}, _site_id), do: answer
  def ask(%{do: {:put, key, value}} = payload, _site_id), do: {:ok, Map.put(payload, key, value)}
  def ask(%{do: :speak}, _site_id), do: {:refuse, Gettext.get_locale(MishkaCmsCore.Gettext)}

  def ask(%{do: :discount} = payload, _site_id),
    do: {:ok, %{payload | unit_price: Money.sub!(payload.unit_price, Money.new(:USD, 1))}}

  def ask(%{do: :rewrite} = payload, _site_id),
    do: {:ok, %{payload | cart: nil, quantity: -1, site_id: "another"}}

  def ask(%{do: :drop}, _site_id), do: {:ok, %{}}

  def ask(%{do: {:meet, test}} = payload, _site_id) do
    send(test, {:met, self()})
    receive(do: (:go_on -> {:ok, payload}))
  end

  def ask(%{do: :raise} = payload, _site_id), do: raise("a bug with #{inspect(payload)}")
  def ask(%{do: :throw} = payload, _site_id), do: throw(payload)
  def ask(%{do: :exit} = payload, _site_id), do: exit({:noproc, {GenServer, :call, [payload]}})
  def ask(%{do: :die}, _site_id), do: Process.exit(self(), :kill)
  def ask(%{do: :no_clause} = payload, _site_id), do: Enum.each([payload], &String.upcase/1)
  def ask(%{do: :key_error} = payload, _site_id), do: Map.fetch!(payload, :no_such_key)
  def ask(%{do: :wrong} = payload, _site_id), do: {:error, payload}
  def ask(%{do: :hang}, _site_id), do: receive(do: (:never -> :ok))
  def ask(payload, _site_id), do: {:ok, payload}
end

defmodule MishkaCommerce.Test.Hooks.AskedNext do
  @moduledoc "A second plugin of the same question, which doubles the price it was given."

  use MishkaCommerce.Plugin.Question,
    on: MishkaCommerce.Events.cart_before_add(),
    key: "test.asked_next",
    label: "The next plugin",
    summary: "Doubles the price.",
    priority: 20

  @impl true
  def ask(%{unit_price: price} = payload, _site_id),
    do: {:ok, %{payload | unit_price: Money.mult!(price, 2)}}

  def ask(payload, _site_id), do: {:ok, payload}
end

defmodule MishkaCommerce.Test.Hooks.Plain do
  @moduledoc "Another package's plain hook on a question, with no contract of Commerce."

  use MishkaInstaller.Event.Hook, event: "commerce:cart:before_add", initial: %{priority: 5}

  @impl true
  def call(%{plain: :refuse} = payload),
    do: {:reply, Map.put(payload, :refuse, "Refused plainly.")}

  def call(%{plain: :halt} = payload), do: {:reply, :halt, payload}
  def call(%{plain: :raise} = payload), do: raise("a bug with #{inspect(payload)}")
  def call(payload), do: {:reply, payload}
end

defmodule MishkaCommerce.Test.Hooks.Heard do
  @moduledoc "A notice's plugin that tells the test what it heard, or fails as the payload says."

  use MishkaCommerce.Plugin.Notice,
    on: MishkaCommerce.Events.order_paid(),
    key: "test.heard",
    label: "The hearing plugin",
    summary: "Tells the test.",
    priority: 20

  @impl true
  def heard(%{test: test} = payload, site_id), do: send(test, {:heard, payload[:order], site_id})
end

defmodule MishkaCommerce.Test.Hooks.HeardBadly do
  @moduledoc "A notice's plugin that comes first and fails as the payload says."

  use MishkaCommerce.Plugin.Notice,
    on: MishkaCommerce.Events.order_paid(),
    key: "test.heard_badly",
    label: "The failing plugin",
    summary: "Fails.",
    priority: 10

  @impl true
  def heard(%{fail: :raise} = payload, _site_id), do: raise("a bug with #{inspect(payload)}")

  def heard(%{fail: :exit} = payload, _site_id),
    do: exit({:noproc, {GenServer, :call, [payload]}})

  def heard(%{fail: :hang}, _site_id), do: receive(do: (:never -> :ok))
  def heard(%{fail: :die}, _site_id), do: Process.exit(self(), :kill)
  def heard(_payload, _site_id), do: :ok
end

defmodule MishkaCommerce.Test.Hooks.SideCard do
  @moduledoc "A card on the side of an order, for orders of the store it is asked about."

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.order_side(),
    key: "test.side_card",
    label: "Side card",
    summary: "A card beside an order.",
    render: {__MODULE__, :card},
    permissions: ["admin:dashboard:commerce:order"]

  @impl true
  def shown?(context), do: context[:hide] != true

  @doc false
  def card(assigns), do: assigns
end

defmodule MishkaCommerce.Test.Hooks.CoffeeCard do
  @moduledoc "A card a plugin puts on the Overview."

  use Phoenix.Component

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.overview_cards(),
    key: "test_coffee",
    label: "Coffee",
    summary: "How much coffee is left.",
    render: {__MODULE__, :card},
    permissions: ["admin:dashboard:commerce:order"]

  @doc false
  def card(assigns), do: ~H"<p>Two bags are left.</p>"

  @doc "Its key."
  def key, do: "test_coffee"
end

defmodule MishkaCommerce.Test.Hooks.QuietCard do
  @moduledoc "A card a store has to switch on."

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.order_side(),
    key: "test.quiet_card",
    label: "Quiet card",
    summary: "A card that is off until a store wants it.",
    render: {MishkaCommerce.Test.Hooks.SideCard, :card},
    on_by_default: false
end

defmodule MishkaCommerce.Test.Kinds.Rate do
  @moduledoc "A plugin kind as an area writes one, on a list no area has filled yet."

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  guardedstruct using: {__MODULE__, :joins} do
    callback :quote, [cart :: map()], {:ok, integer()} | :none
  end

  @doc false
  def event, do: MishkaCommerce.Events.shipping_rates()

  @doc false
  def joins(opts), do: MishkaCommerce.Plugin.joins(event(), opts)
end

defmodule MishkaCommerce.Test.Hooks.FlatRate do
  @moduledoc "A plugin of the test's kind."

  use MishkaCommerce.Test.Kinds.Rate,
    key: "test.flat",
    label: "Flat rate",
    summary: "One price.",
    priority: 20

  @impl true
  def quote(_cart), do: {:ok, 500}
end

defmodule MishkaCommerce.Test.Hooks.FreeRate do
  @moduledoc "Another plugin of the test's kind, before the first."

  use MishkaCommerce.Test.Kinds.Rate,
    key: "test.free",
    label: "Free delivery",
    summary: "No price.",
    priority: 10

  @impl true
  def quote(_cart), do: {:ok, 0}
end

defmodule MishkaCommerce.Test.Hooks.Buyers do
  @moduledoc "A part in each place of the buyers' pages, which says where it is and about whom."

  use Phoenix.Component

  @places [
    CustomersTiles: MishkaCommerce.Events.customers_tiles(),
    CustomersGroups: MishkaCommerce.Events.customers_groups(),
    CustomerActions: MishkaCommerce.Events.customer_actions(),
    CustomerTiles: MishkaCommerce.Events.customer_tiles(),
    CustomerMain: MishkaCommerce.Events.customer_main(),
    CustomerCredit: MishkaCommerce.Events.customer_credit(),
    CustomerTimeline: MishkaCommerce.Events.customer_timeline(),
    CustomerSide: MishkaCommerce.Events.customer_side()
  ]

  for {name, place} <- @places do
    defmodule Module.concat(__MODULE__, name) do
      @moduledoc false

      use MishkaCommerce.Slot,
        place: place,
        key: "test.#{String.replace(place, ":", "_")}",
        label: "Test part",
        summary: "Says where it is.",
        render: {MishkaCommerce.Test.Hooks.Buyers, :part},
        permissions: ["admin:dashboard:commerce:customer"]
    end
  end

  @doc "Every part."
  @spec all() :: [module()]
  def all, do: for({name, _place} <- @places, do: Module.concat(__MODULE__, name))

  @doc "The part."
  @spec part(map()) :: Phoenix.LiveView.Rendered.t()
  def part(assigns) do
    ~H"""
    <span>Part of {@part.key} for {@record && @record.id}</span>
    """
  end
end

for {name, place} <- [
      ProviderSide: MishkaCommerce.Events.provider_side(),
      TaxBuyers: MishkaCommerce.Events.tax_buyers()
    ] do
  defmodule Module.concat(MishkaCommerce.Test.Hooks, name) do
    @moduledoc "A part of the pages of getting paid."

    use MishkaCommerce.Slot,
      place: place,
      key: "test." <> (name |> Atom.to_string() |> Macro.underscore()),
      label: "Accountant",
      summary: "Says where it is.",
      render: {__MODULE__, :part},
      permissions: ["admin:dashboard:commerce:payment"]

    import Phoenix.Component, only: [sigil_H: 2]

    @doc false
    def part(assigns) do
      ~H"""
      <div data-testid={@part.key}>about {(@record && @record.id) || "the store"}</div>
      """
    end
  end
end

defmodule MishkaCommerce.Test.Hooks.Orders do
  @moduledoc "A part in each place of the orders' pages, which says where it is and of which order."

  use Phoenix.Component

  @places [
    Filters: MishkaCommerce.Events.orders_filters(),
    Columns: MishkaCommerce.Events.orders_columns(),
    Actions: MishkaCommerce.Events.order_actions(),
    Main: MishkaCommerce.Events.order_main(),
    Timeline: MishkaCommerce.Events.order_timeline(),
    Side: MishkaCommerce.Events.order_side(),
    Risk: MishkaCommerce.Events.order_risk()
  ]

  for {name, place} <- @places do
    defmodule Module.concat(__MODULE__, name) do
      @moduledoc false

      use MishkaCommerce.Slot,
        place: place,
        key: "test.#{String.replace(place, ":", "_")}",
        label: "Test part",
        summary: "Says where it is.",
        render: {MishkaCommerce.Test.Hooks.Orders, :part},
        permissions: ["admin:dashboard:commerce:order"]
    end
  end

  defmodule Bulk do
    @moduledoc "A press for the picked orders."

    use MishkaCommerce.Slot,
      place: MishkaCommerce.Events.orders_bulk_actions(),
      key: "test.orders_bulk",
      label: "Send to the warehouse",
      summary: "Hands the picked orders to the warehouse.",
      icon: "truck",
      handle: {__MODULE__, :send_all}

    @doc false
    def send_all(socket, %{"ids" => ids}),
      do: MishkaGervaz.Toast.push(socket, :ok, "Handed #{length(ids)} to the warehouse")
  end

  @doc "Every part that draws."
  @spec all() :: [module()]
  def all, do: for({name, _place} <- @places, do: Module.concat(__MODULE__, name))

  @doc "The part."
  @spec part(map()) :: Phoenix.LiveView.Rendered.t()
  def part(assigns) do
    ~H"""
    <span>Part of {@part.key} for {@record && @record.id}</span>
    """
  end
end

defmodule MishkaCommerce.Test.Hooks.PayByInvoice do
  @moduledoc "A way to pay another package brings, for a provider that is here already."

  use MishkaCommerce.Plugin.PayWay,
    key: "test.invoice",
    label: "Pay by invoice",
    summary: "The buyer gets an invoice and pays it later.",
    provider: "offline",
    method: "invoice",
    by_hand: true
end

defmodule MishkaCommerce.Test.Hooks.Offers do
  @moduledoc "A part in each place of the page of one discount."

  @places [
    DiscountActions: MishkaCommerce.Events.discount_actions(),
    DiscountSide: MishkaCommerce.Events.discount_side()
  ]

  for {name, place} <- @places do
    defmodule Module.concat(__MODULE__, name) do
      @moduledoc false

      use MishkaCommerce.Slot,
        place: place,
        key: "test.#{String.replace(place, ":", "_")}",
        label: "Test part",
        summary: "Says where it is.",
        render: {MishkaCommerce.Test.Hooks.Buyers, :part},
        permissions: ["admin:dashboard:commerce:discount"]
    end
  end

  @doc "Every part."
  @spec all() :: [module()]
  def all, do: for({name, _place} <- @places, do: Module.concat(__MODULE__, name))
end

defmodule MishkaCommerce.Test.Hooks.StockFilter do
  @moduledoc "A filter of the Stock page's list."

  use Phoenix.Component

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.stock_filters(),
    key: "test.stock_filter",
    label: "Supplier",
    summary: "Says where it is.",
    render: {__MODULE__, :part},
    permissions: ["admin:dashboard:commerce:stock"]

  @doc false
  def part(assigns), do: ~H|<span data-testid="test-stock-filter">Any supplier</span>|
end

defmodule MishkaCommerce.Test.Hooks.StockPlaces do
  @moduledoc "A line under the places of the Stock page."

  use Phoenix.Component

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.stock_locations(),
    key: "test.stock_places",
    label: "Warehouse",
    summary: "Says where it is.",
    render: {__MODULE__, :part},
    permissions: ["admin:dashboard:commerce:stock"]

  @doc false
  def part(assigns), do: ~H|<div data-testid="test-stock-places">Bins of the warehouse</div>|
end

defmodule MishkaCommerce.Test.Hooks.Bank do
  @moduledoc "Knows two rates of the dollar, and one that is no rate."

  use MishkaCommerce.Plugin.Market,
    key: "test.bank",
    label: "Test bank",
    summary: "Two rates of the dollar."

  @at ~U[2026-12-20 15:00:00Z]

  @impl true
  def rates("USD", _site_id) do
    %{
      "EUR" => %{rate: Decimal.new("0.9"), at: @at},
      "JPY" => %{rate: Decimal.new("150"), at: @at}
    }
  end

  def rates(_base, _site_id), do: %{}
end

defmodule MishkaCommerce.Test.Hooks.BrokenBank do
  @moduledoc "A plugin of rates that fails."

  use MishkaCommerce.Plugin.Market,
    key: "test.broken_bank",
    label: "Broken bank",
    summary: "Fails."

  @impl true
  def rates(_base, site_id), do: raise("no rate for #{site_id}")
end

defmodule MishkaCommerce.Test.Hooks.CardTexts do
  @moduledoc "Three cards, all written in English and one in every other language."

  use MishkaCommerce.Plugin.Texts,
    key: "test.card_texts",
    label: "Test cards",
    summary: "The words of three cards."

  @impl true
  def counts(_site_id, languages),
    do: Map.new(languages, &{&1, if(&1 == "en", do: {3, 3}, else: {1, 3})})

  @impl true
  def missing(_site_id, "en", _limit), do: []

  def missing(_site_id, _language, limit) do
    Enum.take(
      [
        %{id: "1", name: "Mug card", what: "Name", state: :not_started, path: "/admin/dashboard"},
        %{id: "2", name: "Bowl card", what: "Text", state: :partly, path: nil}
      ],
      limit
    )
  end
end

defmodule MishkaCommerce.Test.Hooks.GiftSection do
  @moduledoc "A card of the Settings page."

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.settings_sections(),
    key: "test.gift_section",
    label: "Gift wrapping",
    summary: "A card of the Settings page.",
    area: "side",
    render: {__MODULE__, :card}

  import Phoenix.Component, only: [sigil_H: 2]

  @doc false
  def card(assigns), do: ~H|<div data-testid="gift-section">Gifts of {@context.site_name}</div>|
end

defmodule MishkaCommerce.Test.Hooks.Rules do
  @moduledoc "Three rules, as an area defines its own."

  use MishkaInstaller.Event.Hook, event: "settings:register", initial: %{priority: 50}

  alias MishkaCommerce.Settings

  @impl true
  def call(%{definitions: definitions} = data) do
    rules = [
      Settings.define("commerce.test.guests", :boolean,
        default: true,
        group: "orders",
        label: "Order without an account",
        description: "A buyer needs no password."
      ),
      Settings.define("commerce.test.unpaid_days", :integer,
        default: 3,
        min: 1,
        max: 14,
        unit: "days",
        group: "orders",
        label: "Cancel an unpaid order after"
      ),
      Settings.define("commerce.test.hide_sold_out", :boolean,
        default: false,
        group: "stock",
        label: "Hide what is sold out"
      )
    ]

    {:reply, %{data | definitions: definitions ++ rules}}
  end
end

defmodule MishkaCommerce.Test.Hooks.ProductColumn do
  @moduledoc "A column of the products list."

  use MishkaCommerce.Slot,
    place: "commerce:products:columns",
    key: "test.product_column",
    label: "Stars",
    summary: "The stars of a product.",
    render: {__MODULE__, :cell}

  import Phoenix.Component, only: [sigil_H: 2]

  @doc false
  def cell(assigns), do: ~H|<span data-testid="test-stars">five of {@record.id}</span>|
end

defmodule MishkaCommerce.Test.Hooks.ProductFilter do
  @moduledoc "A filter of the products list and of its price grid."

  use MishkaCommerce.Slot,
    place: "commerce:products:filters",
    key: "test.product_filter",
    label: "Rated",
    summary: "Only the rated ones.",
    render: {__MODULE__, :filter}

  import Phoenix.Component, only: [sigil_H: 2]

  @doc false
  def filter(assigns), do: ~H|<span data-testid="test-rated">Rated only</span>|
end

defmodule MishkaCommerce.Test.Hooks.GridColumn do
  @moduledoc "A column of the price grid."

  use MishkaCommerce.Slot,
    place: "commerce:products:grid_columns",
    key: "test.grid_column",
    label: "Shelf label",
    summary: "The label of a variant.",
    render: {__MODULE__, :cell}

  import Phoenix.Component, only: [sigil_H: 2]

  @doc false
  def cell(assigns), do: ~H|<span data-testid="test-label">label {@record.sku}</span>|
end

defmodule MishkaCommerce.Test.Hooks.ProductAction do
  @moduledoc "A button of the page One product, which says what it did in the page's title."

  use MishkaCommerce.Slot,
    place: "commerce:product:actions",
    key: "test.product_action",
    label: "Print a label",
    summary: "Prints the label of a product.",
    icon: "print",
    handle: {__MODULE__, :print}

  @doc false
  def print(socket, _params),
    do: MishkaGervaz.Toast.push(socket, :ok, "Printed #{socket.assigns.product.id}")
end

for {name, place, subject} <- [
      {CustomerAction, MishkaCommerce.Events.customer_actions(), :customer},
      {DiscountAction, MishkaCommerce.Events.discount_actions(), :discount}
    ] do
  defmodule Module.concat(MishkaCommerce.Test.Hooks, name) do
    @moduledoc "A button in the head of a record page, with no look of its own."

    use MishkaCommerce.Slot,
      place: place,
      key: "test.#{subject}_action",
      label: "Print a card",
      summary: "Prints a card.",
      icon: "print",
      handle: {__MODULE__, :print}

    @subject subject

    @doc false
    def print(socket, _params),
      do: MishkaGervaz.Toast.push(socket, :ok, "Printed #{socket.assigns[@subject].id}")
  end
end

for {name, place} <- [
      ProductMain: "commerce:product:main",
      ProductSide: "commerce:product:side",
      ProductTimeline: "commerce:product:timeline",
      ProductPhone: "commerce:mobile:product"
    ] do
  defmodule Module.concat(MishkaCommerce.Test.Hooks, name) do
    @moduledoc "A card of the page One product."

    use MishkaCommerce.Slot,
      place: place,
      key: "test." <> (name |> Atom.to_string() |> Macro.underscore()),
      label: "Reviews",
      summary: "What buyers say of a product.",
      render: {__MODULE__, :card}

    import Phoenix.Component, only: [sigil_H: 2]

    @doc false
    def card(assigns), do: ~H|<div data-testid={@part.key}>said of {@record.id}</div>|
  end
end

for {name, place} <- [
      EditSection: "commerce:product_edit:sections",
      EditSet: "commerce:product_edit:set",
      EditRelated: "commerce:product_edit:related",
      EditSoldOut: "commerce:product_edit:sold_out"
    ] do
  defmodule Module.concat(MishkaCommerce.Test.Hooks, name) do
    @moduledoc "A section of the product editor; `@record` is nothing while the product is not made yet."

    use MishkaCommerce.Slot,
      place: place,
      key: "test." <> (name |> Atom.to_string() |> Macro.underscore()),
      label: "Engraving",
      summary: "Words a buyer has cut in it.",
      render: {__MODULE__, :card}

    import Phoenix.Component, only: [sigil_H: 2]

    @doc false
    def card(assigns),
      do:
        ~H|<div data-testid={@part.key}>Engraving of {if @record, do: "it", else: "a new one"}</div>|
  end
end

defmodule MishkaCommerce.Test.Kinds.License do
  @moduledoc "A product kind that asks for a key on the product and on each variant."

  use MishkaCommerce.Plugin.ProductKind,
    key: "license",
    label: "License",
    summary: "Asks another service for a license."

  alias MishkaCommerce.Test.Kinds.Voucher

  defmodule Fields do
    @moduledoc "A secret, and a number that is none."

    use GuardedStruct

    guardedstruct do
      field :api_key, String.t(), derives: "validate(string)"
      field :seats, integer(), default: 1, derives: "validate(integer, min_len=1, max_len=50)"
    end
  end

  @impl true
  def editor_section(_product_or_variant), do: Fields

  @impl true
  defdelegate needs_delivery?(sold), to: Voucher
  @impl true
  defdelegate tracks_stock?(sold), to: Voucher
  @impl true
  def can_sell(_sold, _quantity), do: :ok
  @impl true
  defdelegate fulfil(line, buyer), to: Voucher
  @impl true
  defdelegate revoke(line, units, why), to: Voucher
  @impl true
  defdelegate restore(line, units), to: Voucher
  @impl true
  defdelegate buyer_parts(line, buyer), to: Voucher
  @impl true
  defdelegate line_state(line), to: Voucher
  @impl true
  defdelegate erase(buyer, site_id), to: Voucher
  @impl true
  defdelegate export(buyer, site_id), to: Voucher
  @impl true
  defdelegate numbers(site_id, days), to: Voucher
end

defmodule MishkaCommerce.Test.Hooks.LateCourier do
  @moduledoc "A line of \"Needs you\" of another extension, with one that opens another site and one of which there is none."

  use MishkaCommerce.Plugin.Need,
    key: "my_shop.late_courier",
    label: "Late couriers",
    summary: "Says when a courier did not come."

  @impl true
  def lines(_user) do
    late = %{
      id: "late",
      title: "A courier did not come",
      count: 3,
      icon: "truck",
      tone: :bad,
      priority: 5,
      link: "/admin/dashboard/my_shop/couriers"
    }

    [
      late,
      %{late | id: "nowhere", link: "https://example.com"},
      %{late | id: "none", count: 0}
    ]
  end
end

defmodule MishkaCommerce.Test.Hooks.BrokenNeed do
  @moduledoc "A line that cannot be read."

  use MishkaCommerce.Plugin.Need,
    key: "my_shop.broken_need",
    label: "Broken",
    summary: "Fails."

  @impl true
  def lines(%{site_id: _any}), do: raise("no answer")
end
