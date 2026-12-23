# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.Fields do
  @moduledoc """
  What the forms of the delivery ask and when. The page hands what it knows of the store in the `defaults` of a form: its
  `site_id`, `currency` and `weight_unit`, and its `home` country.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Delivery.{Kinds, Places, Rates}
  alias MishkaCommerce.Helpers.{FormStore, Reader}
  alias MishkaCommerceWeb.FieldTypes.{Countries, Measure, Money, StructFields}
  alias MishkaCommerceWeb.Parts.Delivery.Words

  @doc "The zones of the store, one that is paused saying so."
  @spec zones(map()) :: [{String.t(), String.t()}]
  def zones(state) do
    case FormStore.store(state) do
      nil ->
        []

      site_id ->
        [query: [select: [:id, :name, :paused]]]
        |> Kernel.++(Reader.acting(state.current_user, site_id))
        |> MishkaCommerce.list_shipping_zones!()
        |> Enum.map(&{zone(&1), &1.id})
    end
  end

  defp zone(%{paused: true, name: name}), do: gettext("{$zone}, paused", zone: name)
  defp zone(%{name: name}), do: name

  @doc "How a price is worked out in this store, the plugins' last."
  @spec kinds(map()) :: [{String.t(), String.t()}]
  def kinds(state), do: state |> FormStore.store() |> Kinds.choices()

  defp kind(state), do: FormStore.value(state, :kind) || "standard"

  @doc "Whether the price is one of Commerce's own."
  @spec built_in?(map()) :: boolean()
  def built_in?(state), do: kind(state) in Kinds.built_in()

  @doc "Whether the price goes by what the cart comes to."
  @spec by_total?(map()) :: boolean()
  def by_total?(state), do: kind(state) == "by_total"

  @doc "Whether a heavy parcel can cost more."
  @spec by_weight?(map()) :: boolean()
  def by_weight?(state), do: kind(state) == "standard"

  @doc "Whether the kind is a plugin's that asks for something of its own."
  @spec plugin?(map()) :: boolean()
  def plugin?(state), do: not is_nil(plugin_fields(state))

  defp plugin_fields(state) do
    case FormStore.store(state) do
      nil -> nil
      site_id -> state |> kind() |> Kinds.fields(site_id)
    end
  end

  @doc "The fields of a plugin's kind, from its own struct."
  @spec plugin(map()) :: keyword()
  def plugin(state) do
    case plugin_fields(state) do
      nil -> []
      fields -> StructFields.options(state, :data, struct: fields)
    end
  end

  @spec price(map()) :: keyword()
  def price(state), do: money(state, :price)

  @spec per_kg(map()) :: keyword()
  def per_kg(state), do: money(state, :per_kg)

  @spec cart(map()) :: keyword()
  def cart(state), do: money(state, :cart)

  defp money(state, what) do
    case FormStore.currency(state) do
      nil -> Money.options(state, kept: :amount)
      currency -> Money.options(state, kept: :amount, max: Kinds.most(what, currency))
    end
  end

  @doc "The amounts a price by the size of the cart may have."
  @spec steps(map()) :: keyword()
  def steps(state) do
    case FormStore.currency(state) do
      nil ->
        []

      currency ->
        [currency: currency] ++
          for(what <- [:cart, :price], do: {what, Kinds.most(what, currency)})
    end
  end

  @doc "The countries that are in no zone yet, and the rest of the world while no zone has it."
  @spec countries(map()) :: keyword()
  def countries(state) do
    held = held(state)

    [
      only: Countries.codes() -- Map.keys(held),
      held: Map.new(held, fn {code, zone} -> {code, zone.name} end),
      rest: not Map.has_key?(held, Places.rest()),
      home: home(state)
    ]
  end

  defp home(%{defaults: %{home: home}}), do: home
  defp home(_state), do: nil

  defp held(state) do
    case FormStore.store(state) do
      nil -> %{}
      site_id -> Delivery.held(site_id)
    end
  end

  defp unit(%{defaults: %{weight_unit: unit}}), do: unit
  defp unit(_state), do: :metric

  @spec weight(map()) :: keyword()
  def weight(state), do: state |> unit() |> Measure.grams(min: 1, max: 20_000)

  @spec distance(map()) :: keyword()
  def distance(state), do: state |> unit() |> Measure.distance(min: 1, max: 100)

  @doc "By postcodes or by a distance, which says whether anything in the store measures one, since without it nobody is near."
  @spec areas(map()) :: [map()]
  def areas(state) do
    [
      %{
        label: gettext("A list of postcodes"),
        value: :postcode,
        icon: "list",
        description: gettext("The surest way: a buyer in one of them can pick it.")
      },
      %{
        label: gettext("A distance from the shop"),
        value: :distance,
        icon: "pin",
        description: measured(FormStore.store(state))
      }
    ]
  end

  defp measured(site_id) do
    if is_binary(site_id) and Rates.measures?(site_id),
      do: gettext("A plugin of this store measures how far the buyer is."),
      else:
        gettext(
          "Needs a plugin that measures how far the buyer is. This store has none, so no buyer would be offered it."
        )
  end

  @spec by_postcode?(map()) :: boolean()
  def by_postcode?(state), do: FormStore.value(state, :by) != :distance

  @spec by_distance?(map()) :: boolean()
  def by_distance?(state), do: not by_postcode?(state)

  @spec arrives() :: [{String.t(), atom()}]
  def arrives, do: Words.arrives_choices()

  @spec ready() :: [{String.t(), atom()}]
  def ready, do: Words.ready_choices()
end
