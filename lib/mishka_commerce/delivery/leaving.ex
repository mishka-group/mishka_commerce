# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Leaving do
  @moduledoc """
  When the pieces of a parcel leave the shelf, and when they go back on it: once each, whoever says it and however often.

  They leave as the parcel does: as the courier gets it, or as the buyer fetches it. They go back when that is taken back. A parcel that is lost or came back
  puts nothing on the shelf: what is in it has to be looked at first, which the returns do (`MishkaCommerce.Stock.put_back/3`).

  `off_the_shelf` keeps that it happened, and the stock keeps one move for each parcel (`MishkaCommerce.Stock.ship/3`), so a second time takes nothing. The shelf never goes
  below zero: when there are fewer than the parcel has, a person is told to count it first. A courier who has the parcel cannot be told so, and such a parcel
  waits with `off_the_shelf: false` until somebody settles it (`MishkaCommerce.Delivery.Changes.Settled`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Catalogue.Variant
  alias MishkaCommerce.Delivery.{Follow, ShipmentLine}
  alias MishkaCommerce.Stock

  @gone [:on_its_way, :out, :delivered, :lost, :back]

  @doc "Takes the pieces off the shelf or puts them back, for a parcel that came from the state `from`."
  @spec moved(struct(), atom(), map() | nil) :: {:ok, struct()} | {:error, term()}
  def moved(%{test: true} = parcel, _from, _actor), do: {:ok, parcel}

  def moved(%{state: state, off_the_shelf: false} = parcel, :packed, actor) when state in @gone,
    do: ship(parcel, actor)

  def moved(%{state: :packed, off_the_shelf: true} = parcel, _from, actor),
    do: unship(parcel, actor)

  def moved(parcel, _from, _actor), do: {:ok, parcel}

  @doc "The same for a parcel its courier has: it left, whatever the shelf says, so a shelf with fewer is counted later."
  @spec left(struct(), atom()) :: {:ok, struct()} | {:error, term()}
  def left(%{site_id: site_id, order_id: order_id} = parcel, from) do
    if parcel.test or from != :packed or Stock.enough?(units(parcel), site_id, order: order_id),
      do: moved(parcel, from, nil),
      else: {:ok, parcel}
  end

  @doc """
  The same for an order the buyer took along in the shop, which has no parcel: its own id stands for one in the log of the stock. When the shelf has fewer than were taken
  its pieces stay held until somebody counted.
  """
  @spec taken_along(struct(), String.t() | {:back, String.t()}, map() | nil) ::
          :ok | {:error, term()}
  def taken_along(%{test: true}, _step, _actor), do: :ok

  def taken_along(%{id: id, site_id: site_id, lines: lines}, "delivered", actor) do
    units = sold(lines, site_id)

    if units != [] and Stock.enough?(units, site_id, order: id),
      do: units |> Stock.ship(site_id, by(id, actor)) |> done(),
      else: :ok
  end

  def taken_along(%{id: id, site_id: site_id}, {:back, "delivered"}, actor),
    do: site_id |> Stock.unship(by(id, actor)) |> done()

  def taken_along(_order, _another_step, _actor), do: :ok

  defp by(id, actor), do: [order: id, shipment: id, actor_id: actor && actor.id]

  defp done({:ok, _moves}), do: :ok
  defp done({:error, error}), do: {:error, error}

  defp ship(%{id: id, site_id: site_id, order_id: order_id} = parcel, actor) do
    units = units(parcel)
    by = [order: order_id, shipment: id, actor_id: actor && actor.id]

    with [] <- Stock.missing(units, site_id, by),
         {:ok, _moves} <- Stock.ship(units, site_id, by) do
      kept(parcel, true)
    else
      [_first | _more] = ids -> {:error, short(ids, parcel)}
      {:error, error} -> {:error, error}
    end
  end

  defp unship(%{id: id, site_id: site_id, order_id: order_id} = parcel, actor) do
    with {:ok, _moves} <-
           Stock.unship(site_id, order: order_id, shipment: id, actor_id: actor && actor.id),
         do: kept(parcel, false)
  end

  defp kept(%{site_id: site_id} = parcel, gone?) do
    Ash.update(parcel, %{off_the_shelf: gone?},
      action: :system_off_the_shelf,
      tenant: site_id,
      authorize?: false
    )
  end

  defp units(%{site_id: site_id} = parcel), do: parcel |> lines() |> sold(site_id)

  defp sold(lines, site_id) do
    ids = for %{variant_id: "" <> _ = id} <- lines, uniq: true, do: id

    sold =
      Variant
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.select([:id])
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> MapSet.new(& &1.id)

    for %{variant_id: id, quantity: units} <- lines,
        id in sold,
        do: %{variant_id: id, quantity: units}
  end

  defp lines(%{id: id, site_id: site_id}) do
    ShipmentLine
    |> Ash.Query.filter(shipment_id == ^id)
    |> Ash.Query.sort(position: :asc)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp short(ids, parcel) do
    names = for line <- lines(parcel), line.variant_id in ids, uniq: true, do: line.name

    {:error, error} =
      case names do
        [name | _more] ->
          Follow.refused(
            gettext("There is not enough of {$product} on the shelf. Count it first.",
              product: name
            )
          )

        [] ->
          Follow.refused(
            gettext("There is not enough of a part of it on the shelf. Count it first.")
          )
      end

    error
  end
end
