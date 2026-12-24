# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.TestLoyalty do
  @moduledoc """
  A whole plugin of several modules, as another package writes one: a step of the order flow, a filter of Orders, a card on its
  own page, a question it is asked and a notice it hears. All go by one key, so they have one switch.
  """

  @key "test_shop.loyalty"

  def key, do: @key

  def modules,
    do: [__MODULE__.Points, __MODULE__.Step, __MODULE__.Filter, __MODULE__.Card, __MODULE__.Asked]

  defmodule Settings do
    @moduledoc "What a store fills in."
    use GuardedStruct

    guardedstruct do
      field :rate, integer(),
        default: 5,
        derives: "validate(integer, min_len=1, max_len=50)",
        hint: "Points for each unit"

      field :api_token, String.t(), derives: "validate(string, max_len=100)"
      field :welcome, boolean(), default: true, derives: "validate(boolean)"
    end

    def secrets, do: [:api_token]
  end

  defmodule Points do
    @moduledoc "Gives the points once an order is paid."
    use MishkaCommerce.Plugin.Notice,
      on: MishkaCommerce.Events.order_paid(),
      key: "test_shop.loyalty",
      label: "Loyalty points",
      summary: "Gives a buyer points for each order.",
      maker: "Test Shop",
      mark: %{icon: "gift", colour: "#fdf3dc", ink: "#8a5a00"},
      settings: MishkaCommerce.TestLoyalty.Settings

    @impl true
    def heard(%{order: :broken}, _site_id), do: raise(ArgumentError, "pat@example.com")
    def heard(_payload, _site_id), do: :ok
  end

  defmodule Step do
    @moduledoc "A step after Delivered."
    use MishkaCommerce.Plugin.FlowStep,
      key: "test_shop.points_given",
      plugin: "test_shop.loyalty",
      label: "Points given",
      summary: "The buyer has the points."
  end

  defmodule Look do
    @moduledoc "What the plugin draws."
    use Phoenix.Component

    def filter(assigns), do: ~H|<span data-testid="loyalty-filter">Loyalty filter</span>|
    def card(assigns), do: ~H|<span data-testid="loyalty-card">Loyalty card</span>|
  end

  defmodule Filter do
    @moduledoc "Beside the filters of Orders."
    use MishkaCommerce.Slot,
      place: MishkaCommerce.Events.orders_filters(),
      key: "test_shop.loyalty_filter",
      plugin: "test_shop.loyalty",
      label: "Loyalty filter",
      summary: "Orders with points.",
      render: {MishkaCommerce.TestLoyalty.Look, :filter}
  end

  defmodule Card do
    @moduledoc "Its card on its own page."
    use MishkaCommerce.Slot,
      place: MishkaCommerce.Events.module_side(),
      key: "test_shop.loyalty_card",
      plugin: "test_shop.loyalty",
      label: "Loyalty card",
      summary: "Its licence.",
      render: {MishkaCommerce.TestLoyalty.Look, :card}
  end

  defmodule Asked do
    @moduledoc "Refuses an order it was told to refuse."
    use MishkaCommerce.Plugin.Question,
      on: MishkaCommerce.Events.order_before_place(),
      key: "test_shop.loyalty_asked",
      plugin: "test_shop.loyalty",
      label: "Points at the checkout",
      summary: "Takes the points off."

    @impl true
    def ask(%{order: :broken}, _site_id), do: raise(ArgumentError, "pat@example.com")
    def ask(payload, _site_id), do: {:ok, payload}
  end
end
