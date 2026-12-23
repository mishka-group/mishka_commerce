# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Offers.Fields do
  @moduledoc """
  What the form of a discount asks and when (`MishkaCommerce.Offers.Fragments.DiscountList`): the choices of its
  fields, and which field belongs to the kind that is picked.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.Segments
  alias MishkaCommerce.Catalogue.Collections
  alias MishkaCommerce.Helpers.{FormStore, TimeZones}
  alias MishkaCommerce.Offers
  alias MishkaCommerce.Offers.{Discount, Kinds}
  alias MishkaCommerceWeb.FieldTypes.{Money, StructFields}

  defdelegate value(state, field), to: FormStore

  @doc "Whether what is typed into a field was refused, so `value/2` has nothing of it."
  @spec refused?(map(), atom()) :: boolean()
  def refused?(%{form: %{source: %AshPhoenix.Form{source: %Changeset{errors: errors}}}}, field),
    do: Enum.any?(errors, &(Map.get(&1, :field) == field))

  def refused?(_state, _field), do: false

  @doc """
  The first day a discount can end: the day it starts, or today in its store when that is later. One that has ended already
  keeps its own last day. `nil` while no store is picked.
  """
  @spec first_end(map()) :: Date.t() | nil
  def first_end(state) do
    case FormStore.store(state) do
      nil -> nil
      site_id -> state |> starts() |> later(TimeZones.today(site_id)) |> or_kept(state)
    end
  end

  defp starts(state), do: if(day_asked?(state), do: value(state, :starts_on))

  defp later(%Date{} = day, today), do: Enum.max([day, today], Date)
  defp later(_none, today), do: today

  defp or_kept(first, %{form: %{source: %{data: %{ends_on: %Date{} = kept}}}}),
    do: Enum.min([first, kept], Date)

  defp or_kept(first, _state), do: first

  @doc "The two ways a buyer gets a discount."
  @spec how() :: [map()]
  def how do
    [
      %{
        label: gettext("With a code"),
        value: false,
        icon: "tag",
        description: gettext("The buyer types it at the checkout.")
      },
      %{
        label: gettext("By itself"),
        value: true,
        icon: "bolt",
        description: gettext("Every cart that fits gets it.")
      }
    ]
  end

  @doc "Whether the discount has a code."
  @spec by_code?(map()) :: boolean()
  def by_code?(state), do: value(state, :automatic) != true

  @doc "Whether the discount being changed is a draft with a code, which can still get another one."
  @spec draft_with_code?(map()) :: boolean()
  def draft_with_code?(state), do: by_code?(state) and value(state, :status) == :draft

  @doc "What a discount of the picked store can give, the plugins' kinds last."
  @spec kinds(map()) :: [{String.t(), String.t()}]
  def kinds(state) do
    built_in() ++
      case FormStore.store(state) do
        nil -> []
        site_id -> Enum.map(Kinds.infos(site_id), &{&1.label, &1.key})
      end
  end

  @doc "The kinds every store has, by their names."
  @spec built_in() :: [{String.t(), String.t()}]
  def built_in do
    [
      {gettext("Percent off"), "percent"},
      {gettext("Money off"), "amount"},
      {gettext("Buy some, get some cheaper"), "buy_x_get_y"},
      {gettext("Free delivery"), "free_delivery"}
    ]
  end

  defp kind(state), do: value(state, :kind) || "percent"

  @spec percent?(map()) :: boolean()
  def percent?(state), do: kind(state) in ["percent", "buy_x_get_y"]

  @spec amount?(map()) :: boolean()
  def amount?(state), do: kind(state) == "amount"

  @spec buy_get?(map()) :: boolean()
  def buy_get?(state), do: kind(state) == "buy_x_get_y"

  @doc "Whether the kind is a plugin's that asks for something of its own."
  @spec plugin?(map()) :: boolean()
  def plugin?(state), do: not is_nil(plugin_fields(state))

  defp plugin_fields(state) do
    with kind when is_binary(kind) <- kind(state),
         false <- kind in Kinds.built_in(),
         site_id when is_binary(site_id) <- FormStore.store(state) do
      Kinds.fields(kind, site_id)
    else
      _built_in_or_no_store -> nil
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

  @spec percent_label() :: String.t()
  def percent_label, do: gettext("Percent off")

  @doc "What the percent is taken off, for a kind where that is not every item."
  @spec percent_help(map()) :: String.t()
  def percent_help(state) do
    if buy_get?(state),
      do: gettext("Off the cheaper items only, from 1 to 100. With 100 they are free."),
      else: gettext("A whole number from 1 to 100.")
  end

  @doc "What no tick means: everything, unless what the discount was for is deleted."
  @spec collections_help(map()) :: String.t()
  def collections_help(state) do
    if lost_what?(state),
      do: gettext("Tick one, pick a product below, or turn on \"For everything you sell\"."),
      else: gettext("Tick none, and pick no product below, and it is for everything you sell.")
  end

  @doc "The box of the amount, with the most the currency allows."
  @spec amount(map()) :: keyword()
  def amount(state) do
    case FormStore.currency(state) do
      nil -> Money.options(state, kept: :amount)
      currency -> Money.options(state, kept: :amount, min: :above_zero, max: Kinds.most(currency))
    end
  end

  @spec cart_from(map()) :: keyword()
  def cart_from(state), do: Money.options(state, kept: :amount, max: Amount.most())

  @doc """
  The segments of the store. Their names alone: who is in one is for who may see the buyers. One that was deleted since
  stays in the list of its discount, as a collection does.
  """
  @spec segments(map()) :: [{String.t(), String.t()}]
  def segments(state) do
    state
    |> FormStore.store()
    |> Segments.names()
    |> with_gone(kept(state, :segment_id), gettext("A deleted segment"))
  end

  @doc """
  The collections of the store. One the discount is for and that was deleted since stays in the list, so a save does not drop
  it without a word.
  """
  @spec collections(map()) :: [{String.t(), String.t()}]
  def collections(state) do
    state
    |> FormStore.store()
    |> Collections.names()
    |> with_gone(kept(state, :collection_ids), gettext("A deleted collection"))
  end

  defp with_gone(known, kept, name) do
    ids = Enum.map(known, &elem(&1, 1))
    known ++ for id <- kept, id not in ids, do: {name, id}
  end

  defp kept(%{form: %{data: %Discount{} = discount}}, field),
    do: discount |> Map.get(field) |> List.wrap()

  defp kept(_new, _field), do: []

  @doc "Whether the collections are asked: the store has some, and the discount is not made one for everything."
  @spec collections?(map()) :: boolean()
  def collections?(state), do: picks?(state) and collections(state) != []

  @doc "Whether products and collections are picked, or everything was asked for in their place."
  @spec picks?(map()) :: boolean()
  def picks?(state), do: value(state, :for_everything) != true

  @doc "Whether all it was for is deleted, so \"for everything\" is a choice to be made on purpose."
  @spec lost_what?(map()) :: boolean()
  def lost_what?(state), do: lost(state).what?

  @doc "Whether its segment is deleted, so \"for every buyer\" is a choice to be made on purpose."
  @spec lost_who?(map()) :: boolean()
  def lost_who?(state), do: lost(state).who?

  @doc "Whether the discount, saved as the form is now, is still for what is deleted alone."
  @spec for_what_is_gone?(map()) :: boolean()
  def for_what_is_gone?(state) do
    %{what?: what?, who?: who?} = lost(state)

    (what? and picks?(state) and same?(state, [:product_ids, :collection_ids])) or
      (who? and value(state, :for_everybody) != true and same?(state, [:segment_id]))
  end

  defp lost(%{form: %{data: %Discount{id: id} = discount}}) when is_binary(id),
    do: Offers.lost(discount)

  defp lost(_new), do: %{what?: false, who?: false}

  defp same?(state, fields),
    do: Enum.all?(fields, &(List.wrap(value(state, &1)) == kept(state, &1)))

  @doc "What a discount may count beside."
  @spec together() :: [map()]
  def together do
    [
      %{
        label: gettext("Nothing else"),
        value: :none,
        description: gettext("No other discount counts with it in the same cart.")
      },
      %{
        label: gettext("Delivery discounts"),
        value: :delivery,
        description: gettext("Free delivery counts too, nothing more.")
      },
      %{
        label: gettext("Any other discount"),
        value: :any,
        description: gettext("Every discount that allows it as well counts too.")
      }
    ]
  end

  @doc "When a new discount starts."
  @spec starts() :: [{String.t(), atom()}]
  def starts do
    [
      {gettext("Now"), :now},
      {gettext("On a day you pick"), :later},
      {gettext("Keep it as a draft"), :draft}
    ]
  end

  @doc "Whether the first day is asked: for a new one only when a day is to be picked."
  @spec day_asked?(map()) :: boolean()
  def day_asked?(%{mode: :create} = state), do: value(state, :start) == :later
  def day_asked?(_state), do: true
end
