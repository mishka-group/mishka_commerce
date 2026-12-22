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
    do: {:ok, %{payload | unit_price_minor: payload.unit_price_minor - 100}}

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
  def ask(%{unit_price_minor: price} = payload, _site_id),
    do: {:ok, %{payload | unit_price_minor: price * 2}}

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
