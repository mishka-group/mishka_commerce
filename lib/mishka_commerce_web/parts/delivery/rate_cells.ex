# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.RateCells do
  @moduledoc "The cells of \"Rates of this zone\" (`MishkaCommerce.Delivery.Fragments.RateList`)."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Delivery.Kinds
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Delivery.Words

  @doc "The name, how long it takes, and that it is the one that is picked for the buyer."
  @spec name(map()) :: Phoenix.LiveView.Rendered.t()
  def name(rate) do
    assigns = %{__changed__: nil, rate: rate}

    ~H"""
    <span class={["block min-w-0", !@rate.offered && "opacity-70"]}>
      <span class="flex flex-wrap items-center gap-1.5">
        <span class="text-[12.5px] font-bold [overflow-wrap:anywhere] text-[#17161a]"><bdi>{@rate.name}</bdi></span>
        <Components.chip :if={@rate.picked}>{gettext("Picked first")}</Components.chip>
      </span>
      <span class="block text-[11px] font-medium text-[#6f6d68]"><bdi>{@rate.takes}</bdi></span>
    </span>
    """
  end

  @spec price(map()) :: Phoenix.LiveView.Rendered.t()
  def price(rate) do
    assigns = %{__changed__: nil, words: Kinds.words(rate, rate.weight_unit)}

    ~H"""
    <span class="text-xs font-semibold text-[#3a382f]">{@words}</span>
    """
  end

  @spec state(map()) :: Phoenix.LiveView.Rendered.t()
  def state(%{zone: zone} = rate) do
    assigns = %{__changed__: nil, pill: Words.rate_pill(rate, zone)}

    ~H"""
    <Components.pill entry={@pill} />
    """
  end

  @doc "The rates of one zone, as the page fixes it."
  @spec by_zone(Ash.Query.t(), String.t(), map()) :: Ash.Query.t()
  def by_zone(query, zone_id, _state), do: Ash.Query.filter(query, zone_id == ^zone_id)

  @spec more() :: String.t()
  def more, do: gettext("Show more rates")

  @spec empty() :: String.t()
  def empty, do: gettext("Without one, buyers in this zone cannot finish the checkout.")
end
