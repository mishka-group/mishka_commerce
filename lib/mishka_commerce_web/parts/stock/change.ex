# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Stock.Change do
  @moduledoc """
  What the forms of the Stock page offer and say: the change of one variant
  (`MishkaCommerce.Stock.Fragments.ShelfTable`), a move between places, a batch and a place.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.{Bidi, Reader}
  alias MishkaCommerce.Stock.{Levels, Shelf}
  alias MishkaCommerceWeb.Parts.Stock.Words

  ## One variant

  @doc "What can happen to the units of a variant."
  @spec ways() :: [map()]
  def ways do
    [
      %{label: gettext("Add"), value: :add, description: gettext("Units came in")},
      %{label: gettext("Take away"), value: :take, description: gettext("Units are gone")},
      %{label: gettext("Set to"), value: :set, description: gettext("You counted the shelf")}
    ]
  end

  @doc "The reasons for the log."
  @spec reasons() :: [{String.t(), atom()}]
  def reasons, do: Words.reasons()

  @doc "What the number is of, when it is the one that was counted."
  @spec units_help(map()) :: String.t() | nil
  def units_help(%{form: %{source: %AshPhoenix.Form{} = form}} = state) do
    case {to_string(AshPhoenix.Form.value(form, :way)), picked_place(form), places?(state)} do
      {"set", nil, true} -> gettext("Units on the shelf to sell, in all places together.")
      {"set", _place, _several} -> gettext("Units on the shelf to sell.")
      _adds_or_takes -> nil
    end
  end

  def units_help(_state), do: nil

  defp picked_place(form), do: picked(AshPhoenix.Form.value(form, :location_id))

  @doc "Whether the number that comes out can be said by now: not for a change that would be refused."
  @spec after?(map()) :: boolean()
  def after?(state), do: is_integer(after_units(state))

  @doc "What can be sold after the change."
  @spec after_words(map()) :: String.t()
  def after_words(state),
    do: gettext("After this: {$count} to sell.", count: Localized.number(after_units(state) || 0))

  defp after_units(%{form: %{source: %AshPhoenix.Form{data: %{levels: levels}} = form}})
       when is_list(levels) do
    way = to_string(AshPhoenix.Form.value(form, :way))
    place = picked_place(form)

    with units when is_integer(units) <- AshPhoenix.Form.value(form, :units),
         by when is_integer(by) <- moves(way, units, levels, place),
         true <- Enum.sum_by(levels, & &1.on_shelf) + by <= Levels.most() do
      max(Levels.free(levels) + by, 0)
    else
      _refused -> nil
    end
  end

  defp after_units(_state), do: nil

  defp moves("take", units, levels, place) do
    if units <= min(Levels.free(levels), here(levels, place)), do: -units
  end

  defp moves("set", units, levels, place), do: units - here(levels, place)
  defp moves(_add, units, _levels, _place), do: units

  defp here(levels, nil), do: Levels.free(levels)

  defp here(levels, place),
    do: Enum.sum_by(levels, &if(&1.location_id == place, do: &1.on_shelf - &1.held, else: 0))

  @doc """
  The form's `before_save`: a counted number is compared with the one the person saw as they counted, of the place they
  picked or of all of them.
  """
  @spec seen(map(), map()) :: map()
  def seen(%{"form" => %{"way" => "set"} = values} = params, state) do
    case state do
      %{form: %{source: %{data: %{levels: levels}}}} when is_list(levels) ->
        free = levels |> here(picked(values["location_id"])) |> max(0)
        %{params | "form" => Map.put(values, "seen", free)}

      _unread ->
        params
    end
  end

  def seen(%{"form" => values} = params, _state),
    do: %{params | "form" => Map.delete(values, "seen")}

  def seen(params, _state), do: params

  ## Places

  @doc "The places of the form's store, the Shop first."
  @spec places(map()) :: [{String.t(), String.t()}]
  def places(state) do
    for %{id: id, name: name, units: units} <- of_store(state),
        do: {Bidi.dotted([name, Words.units(units)]), id}
  end

  @doc "The places of the store of the variant that is changed, each with what of it can be sold from there."
  @spec places_of(map()) :: [{String.t(), String.t()}]
  def places_of(%{form: %{source: %AshPhoenix.Form{data: %{levels: levels}}}} = state)
      when is_list(levels) do
    for %{id: id, name: name} <- of_store(state) do
      count = levels |> here(id) |> Localized.number()
      {gettext("{$place} · {$count} of it here", place: name, count: count), id}
    end
  end

  def places_of(state), do: places(state)

  @doc "Whether the form's store has more than one place to choose from."
  @spec places?(map()) :: boolean()
  def places?(state), do: match?([_shop, _another | _more], of_store(state))

  defp of_store(%{current_user: user} = state) when is_map(user) do
    case site_id(state) do
      nil ->
        []

      site_id ->
        MishkaCommerce.list_places!(Reader.acting(user, site_id))
    end
  end

  defp of_store(_nobody), do: []

  @doc "The store the form is about: its record's, the reader's, or the one picked in it."
  @spec site_id(map()) :: String.t() | nil
  def site_id(%{current_user: %{site_id: site_id}}) when is_binary(site_id), do: site_id

  def site_id(%{form: %{source: %AshPhoenix.Form{} = form}}) do
    case form.data do
      %{site_id: site_id} when is_binary(site_id) -> site_id
      _new -> picked(AshPhoenix.Form.value(form, :site_id))
    end
  end

  def site_id(_state), do: nil

  defp picked(id) do
    case Ecto.UUID.cast(id) do
      {:ok, id} -> id
      :error -> nil
    end
  end

  ## A variant to pick

  @doc "The variants of the store that have units of their own."
  @spec variants(Ash.Query.t(), map()) :: Ash.Query.t()
  def variants(query, state) do
    case site_id(state) do
      nil ->
        Ash.Query.filter(query, false)

      site_id ->
        query
        |> Ash.Query.filter(site_id == ^site_id and not is_set)
        |> Ash.Query.load([:name, :to_sell])
        |> Ash.Query.sort(name: :asc, position: :asc)
    end
  end

  @doc "The variants a batch's form has picked, as `{label, id}` in the order of the pick."
  @spec picked_variants(map()) :: [{String.t(), String.t()}]
  def picked_variants(state) do
    labels = state |> site_id() |> labels(picked_ids(state), state)
    for id <- picked_ids(state), is_map_key(labels, id), do: {labels[id], id}
  end

  defp labels(site_id, ids, _state) when is_nil(site_id) or ids == [], do: %{}

  defp labels(site_id, ids, %{current_user: user} = state) do
    Shelf
    |> Ash.Query.filter(id in ^ids)
    |> variants(state)
    |> Ash.read!(Reader.acting(user, site_id))
    |> Map.new(&{&1.id, variant_label(&1)})
  end

  @doc "Whether the batch's form has a variant picked."
  @spec picked_any?(map()) :: boolean()
  def picked_any?(state), do: picked_ids(state) != []

  defp picked_ids(%{field_values: %{variant_ids: ids}}) when is_list(ids),
    do: for(id <- ids, id = picked(id), do: id)

  defp picked_ids(_state), do: []

  @doc "Those of them that are in the place the units leave, with how many can go from there."
  @spec variants_there(Ash.Query.t(), map()) :: Ash.Query.t()
  def variants_there(query, state) do
    query = variants(query, state)

    case from(state) do
      nil ->
        query

      from_id ->
        query
        |> Ash.Query.filter(exists(levels, location_id == ^from_id and on_shelf > 0))
        |> Ash.Query.load(there: %{location_id: from_id})
    end
  end

  defp from(%{form: %{source: %AshPhoenix.Form{} = form}}),
    do: picked(AshPhoenix.Form.value(form, :from_id))

  defp from(_state), do: nil

  @doc "How a variant reads in the picker of a move: with what can go from the place the units leave."
  @spec there_label(map()) :: String.t()
  def there_label(%{sku: sku, there: units} = shelf) when is_integer(units),
    do:
      Bidi.dotted([
        Words.variant(shelf),
        sku,
        gettext("{$count} here", count: Localized.number(units))
      ])

  def there_label(shelf), do: variant_label(shelf)

  @doc "How a variant reads in a picker."
  @spec variant_label(map()) :: String.t()
  def variant_label(%{sku: sku, to_sell: units} = shelf) when is_integer(units) do
    to_sell = gettext("{$count} to sell", count: Localized.number(units))
    Bidi.dotted([Words.variant(shelf), sku, to_sell])
  end

  def variant_label(%{sku: sku} = shelf), do: Bidi.dotted([Words.variant(shelf), sku])
end
