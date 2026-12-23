# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.OrderForms do
  @moduledoc """
  What the forms of the pages Orders and One order offer: the products on sale, the ways to pay, and what the page of an order handed them
  in their `defaults`.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Helpers.{Bidi, FormStore}
  alias MishkaCommerce.{Money, Pay}
  alias MishkaCommerceWeb.FieldTypes

  @doc "The variants of live products of the form's store, for the picker."
  @spec sold(Ash.Query.t(), map()) :: Ash.Query.t()
  def sold(query, state) do
    case FormStore.store(state) do
      nil -> Ash.Query.filter(query, false)
      site_id -> on_sale(query, site_id)
    end
  end

  @doc "What of `query` the store `site_id` sells, with what `sold_label/1` says of it."
  @spec on_sale(Ash.Query.t(), String.t()) :: Ash.Query.t()
  def on_sale(query, site_id) do
    [main | _others] = Languages.site(site_id)

    query
    |> Ash.Query.filter(site_id == ^site_id and active and product.status == :live)
    |> Ash.Query.load([:units_left, :charged_in, name_in: %{language: main}])
    |> Ash.Query.sort([:product_id, :position])
  end

  @doc "How a variant reads in the picker: with its price and how many are left."
  @spec sold_label(map()) :: String.t()
  def sold_label(variant) do
    options = variant.option_values |> Map.values() |> Enum.join(" / ")

    Bidi.dotted([
      variant.name_in,
      options,
      variant.sku,
      price(variant),
      units_left(variant.units_left)
    ])
  end

  defp price(%{price_minor: nil}), do: gettext("no price yet")

  defp price(%{price_minor: minor, charged_in: currency}) do
    case Money.new(minor, currency) do
      {:ok, money} -> Money.format(money)
      _no_currency -> nil
    end
  end

  defp units_left(units) when is_integer(units),
    do: gettext("{$count} in stock", count: Localized.number(units))

  defp units_left(_not_counted), do: nil

  @doc "How the goods of a new order reach the buyer."
  @spec sends() :: [map()]
  def sends do
    [
      %{
        label: gettext("Handed over"),
        value: :handed,
        description: gettext("The buyer has it already")
      },
      %{
        label: gettext("Send it"),
        value: :sent,
        description: gettext("By the cheapest way the store has")
      }
    ]
  end

  @doc "Whether the new order is sent."
  @spec sent?(map()) :: boolean()
  def sent?(state), do: to_string(FormStore.value(state, :send)) == "sent"

  @doc "How a new order can be paid in the form's store."
  @spec pays(map()) :: [{String.t(), String.t()}]
  def pays(state) do
    case FormStore.store(state) do
      nil -> []
      site_id -> site_id |> Pay.ways() |> Enum.filter(&(&1.key_set == :live)) |> offered()
    end
  end

  defp offered(ways) do
    {hand, page} = Enum.split_with(ways, & &1.by_hand)

    paid =
      for way <- hand, do: {gettext("Paid already: {$way}", way: way.label), "paid:" <> way.key}

    waits = for way <- hand, do: {way.label, way.key}

    link =
      if page != [], do: [{gettext("A payment link you send the buyer"), "link"}], else: []

    paid ++ link ++ waits ++ [{gettext("Decide later"), "later"}]
  end

  ## On the page of one order

  @doc "The lines of the order the page handed, each with its id."
  @spec lines(map()) :: [{String.t(), String.t()}]
  def lines(%{defaults: %{lines: lines}}), do: lines
  def lines(_state), do: []

  @doc "The ways the order can be sent, as the page read them."
  @spec deliveries(map()) :: [{String.t(), String.t()}]
  def deliveries(%{defaults: %{deliveries: deliveries}}), do: deliveries
  def deliveries(_state), do: []

  @doc "Whether there is a delivery to choose."
  @spec delivered?(map()) :: boolean()
  def delivered?(state), do: deliveries(state) != []

  @doc "The bounds of the amount of a refund."
  @spec refundable(map()) :: keyword()
  def refundable(%{defaults: %{left: %{minor: left}}} = state),
    do: FieldTypes.Money.options(state, min: 1, max: left)

  def refundable(state), do: FieldTypes.Money.options(state)

  @doc "How much can still go back."
  @spec left(map()) :: String.t() | nil
  def left(%{defaults: %{left: left}}),
    do: gettext("Up to {$left} is left to give back.", left: Money.format(left))

  def left(_state), do: nil
end
