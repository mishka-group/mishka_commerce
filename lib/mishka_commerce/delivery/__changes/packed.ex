# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.Packed do
  @moduledoc """
  Puts pieces of an order in a parcel: those of `pieces`, `[%{line_id:, quantity:}]`, or all that nobody packed yet. The order is locked while they are counted, so of
  two who pack at once no piece is packed twice, and the order goes on to Packed with the parcel that holds the last of them
  (`MishkaCommerce.Delivery.Follow`).

  Without a box it is the usual one of the store, and without a weight it is what the pieces weigh with the box. A parcel the buyer
  fetches gets the code they say at the shop.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.{Box, Couriers, Follow, ShipmentLine}
  alias MishkaCommerce.Delivery.Changes.Happens
  alias MishkaCommerce.Delivery.Helpers.Parcels
  alias MishkaCommerce.Orders.Helpers.Path

  @code_length 4

  @impl true
  def change(%{context: context} = changeset, _opts, %{actor: actor}) do
    by_order? = context[:commerce_by_order] == true

    changeset
    |> then(
      &if(by_order?, do: &1, else: Changeset.before_transaction(&1, fn one -> asked(one) end))
    )
    |> Changeset.before_action(&packed(&1, actor))
    |> Changeset.after_action(&written(&1, &2, actor))
  end

  defp asked(%{valid?: false} = changeset), do: changeset

  defp asked(%{tenant: site_id} = changeset) do
    order_id = Changeset.get_attribute(changeset, :order_id)

    with %{} = order <- Follow.order(order_id, site_id) || not_here(),
         :ok <- Follow.may(order),
         parcels = Follow.parcels(order_id, site_id),
         {:ok, pieces} <- pieces(changeset, order, parcels),
         new = %{state: :packed, lines: pieces},
         {:ok, asked} <- Follow.ask(order, parcels ++ [new]) do
      Changeset.set_context(changeset, %{commerce_parcel_asked: asked})
    else
      {:error, error} -> Changeset.add_error(changeset, error)
    end
  end

  defp not_here, do: Follow.refused(gettext("This order is not here any more."), :order_id)

  defp packed(%{valid?: false} = changeset, _actor), do: changeset

  defp packed(%{tenant: site_id} = changeset, actor) do
    order_id = Changeset.get_attribute(changeset, :order_id)

    with %{} = order <- Follow.order(order_id, site_id, lock?: true) || not_here(),
         :ok <- Follow.may(order),
         parcels = Follow.parcels(order_id, site_id),
         {:ok, pieces} <- pieces(changeset, order, parcels),
         {:ok, box} <- boxed(changeset, site_id) do
      pickup? = Path.pickup?(order)
      weighed? = Changeset.changing_attribute?(changeset, :weight_grams)

      changeset
      |> Changeset.set_context(%{commerce_parcel: %{order: order, pieces: pieces}})
      |> Changeset.force_change_attributes(%{
        part: Enum.max(Enum.map(parcels, & &1.part), fn -> 0 end) + 1,
        way: if(pickup?, do: :pickup, else: :sent),
        test: order.test,
        box_id: box && box.id,
        box_name: box && box.name,
        packed_by_id: actor && actor.id,
        packed_at: DateTime.utc_now(),
        code: if(pickup?, do: code())
      })
      |> Changeset.force_change_attributes(Couriers.of_order(order))
      |> then(
        &if(weighed?,
          do: &1,
          else: Changeset.force_change_attribute(&1, :weight_grams, Parcels.weight(pieces, box))
        )
      )
    else
      {:error, error} -> Changeset.add_error(changeset, error)
    end
  end

  defp pieces(changeset, %{lines: lines}, parcels) do
    left = Parcels.left(lines, parcels)

    wanted =
      case Changeset.get_argument(changeset, :pieces) do
        nil ->
          left

        asked ->
          Enum.reduce(
            asked,
            %{},
            &Map.update(&2, &1.line_id, &1.quantity, fn had -> had + &1.quantity end)
          )
      end

    taken = for line <- lines, units = wanted[line.id], units > 0, do: {line, units}

    cond do
      Enum.any?(wanted, fn {id, units} -> units > Map.get(left, id, 0) end) ->
        Follow.refused(
          gettext("Somebody packed a part of this meanwhile. Look at it again."),
          :pieces
        )

      taken == [] ->
        Follow.refused(gettext("Everything of this order is packed already."), :pieces)

      true ->
        {:ok, Enum.map(taken, &piece/1)}
    end
  end

  defp piece({line, units}) do
    line
    |> Map.take(ShipmentLine.kept())
    |> Map.merge(%{order_line_id: line.id, quantity: units})
  end

  defp boxed(changeset, site_id) do
    if Changeset.changing_attribute?(changeset, :box_id),
      do: changeset |> Changeset.get_attribute(:box_id) |> box(site_id),
      else: {:ok, usual(site_id)}
  end

  @doc "The box a person named, or why it is not there. None is one too: a parcel in its own wrapping."
  @spec box(String.t() | nil, String.t()) :: {:ok, struct() | nil} | {:error, Exception.t()}
  def box(nil, _site_id), do: {:ok, nil}

  def box(id, site_id) do
    Box
    |> Ash.Query.filter(id == ^id and is_nil(removed_at))
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> case do
      nil -> Follow.refused(gettext("This box is not there any more."), :box_id)
      box -> {:ok, box}
    end
  end

  @doc "The box a store packs in unless somebody says otherwise, or nil."
  @spec usual(String.t()) :: struct() | nil
  def usual(site_id) do
    Box
    |> Ash.Query.filter(usual and is_nil(removed_at))
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end

  defp code do
    <<number::32>> = :crypto.strong_rand_bytes(4)

    number
    |> rem(Integer.pow(10, @code_length))
    |> Integer.to_string()
    |> String.pad_leading(@code_length, "0")
  end

  defp written(%{context: %{commerce_parcel: %{pieces: pieces}}} = changeset, parcel, actor) do
    for piece <- pieces do
      ShipmentLine
      |> Changeset.for_create(:system_write, Map.put(piece, :shipment_id, parcel.id),
        tenant: parcel.site_id,
        authorize?: false
      )
      |> Ash.create!()
    end

    Happens.told(changeset, parcel, nil, :packed, actor)
  end
end
