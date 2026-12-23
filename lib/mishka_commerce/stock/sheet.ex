# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Sheet do
  @moduledoc """
  One variant, one place and one batch as the Stock page opens them, each read as the person who opens it:

      Stock.Sheet.variant(id, user)
      #=> %{shelf: shelf, currency: "USD", places: [{"Shop", 12}], parts: [], moves: [move]}

  A user of a store finds those of that store alone, and a master on All stores those of every store. What is not
  theirs is nothing, as what does not exist.
  """

  require Ash.Query

  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Stock.{Batch, Location, Shelf, StockLevel, StockMove}

  @latest 6
  @most_of 8
  @numbers [
    :name,
    :to_sell,
    :state,
    :held,
    :on_shelf,
    :pre_ordered,
    :coming,
    :waiting,
    :lasts,
    :is_set,
    :live,
    :sold_lately,
    :sold_out_way,
    :look
  ]

  @typedoc """
  `parts` are those of a set: how many of it one set takes, its shelf, and whether there are enough. `places` has
  the name of each place and the units in it.
  """
  @type variant :: %{
          shelf: struct(),
          currency: String.t(),
          places: [{String.t(), integer()}],
          parts: [{pos_integer(), struct(), boolean()}],
          moves: [struct()]
        }

  @typedoc "`share` is the part of the store's units that is in the place, and `most` what it holds most of."
  @type place :: %{place: struct(), alone?: boolean(), share: float(), most: [struct()]}

  @doc """
  The variant `id`, with its numbers, where it is and its latest changes. The parts of a set belong to the catalogue, which
  who counts the stock need not hold, so which they are is read as the system and their shelves as the person.
  """
  @spec variant(term(), map()) :: variant() | nil
  def variant(id, user) do
    with %Shelf{} = shelf <- one(Shelf, :list, :master_list, id, user, @numbers) do
      opts = Reader.acting(user, shelf.site_id)

      %{
        shelf: shelf,
        currency: MishkaCommerce.public_store_profile!(tenant: shelf.site_id).currency,
        places: if(shelf.is_set, do: [], else: places(id, opts)),
        parts: if(shelf.is_set, do: parts(id, opts), else: []),
        moves: moves(id, opts)
      }
    end
  end

  @doc "The place `id`, with what is in it."
  @spec place(term(), map()) :: place() | nil
  def place(id, user) do
    with %Location{} = place <- one(Location, :places, :master_places, id, user, []) do
      opts = Reader.acting(user, place.site_id)
      places = MishkaCommerce.list_places!(opts)

      %{
        place: place,
        alone?: match?([_one], places),
        share: share(place.units, Enum.sum_by(places, & &1.units)),
        most: most(id, opts)
      }
    end
  end

  @doc "The batch `id`, while it is on its way."
  @spec batch(term(), map()) :: struct() | nil
  def batch(id, user), do: one(Batch, :on_the_way, :master_on_the_way, id, user, [])

  defp one(resource, own, master, id, %{site_id: site_id} = user, load) do
    case Ecto.UUID.cast(id) do
      {:ok, id} ->
        resource
        |> Ash.Query.for_read(Reader.action(site_id, own, master), %{}, Reader.opts(user))
        |> Ash.Query.filter(id == ^id)
        |> Ash.Query.load(load)
        |> Ash.read_one!()

      :error ->
        nil
    end
  end

  defp places(id, opts) do
    held = StockLevel |> Ash.Query.filter(variant_id == ^id) |> Ash.read!(opts)
    units = Map.new(held, &{&1.location_id, &1.on_shelf})
    for place <- MishkaCommerce.list_places!(opts), do: {place.name, units[place.id] || 0}
  end

  defp parts(id, opts) do
    %{parts: parts} = Shelf |> Ash.get!(id, opts) |> Ash.load!([:parts], authorize?: false)
    ids = Enum.map(parts, & &1.part_variant_id)

    shelves =
      Shelf
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.load([:name, :to_sell, :look])
      |> Ash.read!(opts)
      |> Map.new(&{&1.id, &1})

    for %{part_variant_id: part, quantity: quantity} <- parts, shelf = shelves[part] do
      {quantity, shelf, (shelf.to_sell || 0) >= quantity}
    end
  end

  defp moves(id, opts) do
    StockMove
    |> Ash.Query.for_read(:log, %{variant_id: id}, opts)
    |> Ash.Query.load([:to_place, :by])
    |> Ash.Query.limit(@latest)
    |> Ash.read!()
  end

  defp share(_units, 0), do: 0.0
  defp share(units, all), do: units / all

  defp most(id, opts) do
    StockLevel
    |> Ash.Query.filter(location_id == ^id and on_shelf > 0)
    |> Ash.Query.sort(on_shelf: :desc)
    |> Ash.Query.limit(@most_of)
    |> Ash.Query.load(shelf: [:name, :look])
    |> Ash.read!(opts)
  end
end
