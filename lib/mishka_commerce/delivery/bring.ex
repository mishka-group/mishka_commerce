# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Bring do
  @moduledoc """
  What happens to the parcels when a person moves the order itself: Packed puts all that is left in one parcel, Shipped hands over those that wait,
  Delivered says that the buyer has them, and Undo takes back what the same press did.

  It runs inside the transaction of the order, which is locked, and through the actions of a parcel, so the shelf, the emails and the plugins hear the same as from the page
  Fulfilment. An order with nothing to send, such as one of files alone, has no parcel and moves by itself.
  One the buyer took along in the shop has none either: its pieces leave the shelf as it is Delivered.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Delivery.{Follow, Leaving, Shipment}
  alias MishkaCommerce.Delivery.Helpers.Parcels
  alias MishkaCommerce.Orders.Helpers.Path

  @steps Path.by_parcels()
  @undoes %{
    "packed" => {:open, :packed_at, [:packed]},
    "shipped" => {:take_back, :handed_at, [:on_its_way]},
    "delivered" => {:not_arrived, :delivered_at, [:delivered]}
  }

  @doc "Brings the parcels of `order` to the step, or takes back what brought it to `{:back, step}`."
  @spec parcels(struct(), String.t() | {:back, String.t()}, map() | nil) ::
          :ok | {:error, term()}
  def parcels(order, {:back, key}, actor) when key in @steps,
    do: brought(order, {:back, key}, actor)

  def parcels(order, key, actor) when key in @steps, do: brought(order, key, actor)
  def parcels(_order, _another_step, _actor), do: :ok

  defp brought(order, step, actor) do
    order = Ash.load!(order, :lines, tenant: order.site_id, authorize?: false)

    cond do
      Path.handed?(order) -> Leaving.taken_along(order, step, actor)
      not Parcels.sent?(order.lines) -> :ok
      true -> brought(step, order, Follow.parcels(order.id, order.site_id), actor)
    end
  end

  defp brought({:back, key}, order, parcels, actor) do
    {action, at, states} = @undoes[key]
    there = Enum.filter(parcels, &(&1.state in states))
    now = Enum.filter(there, &(DateTime.compare(Map.fetch!(&1, at), order.step_since) != :lt))
    last = there |> Enum.sort_by(&Map.fetch!(&1, at), {:desc, DateTime}) |> Enum.take(1)
    each(if(now == [], do: last, else: now), action, actor)
  end

  defp brought("packed", order, parcels, actor), do: packed(order, parcels, actor)

  defp brought(key, order, parcels, actor) when key in ["shipped", "delivered"] do
    with :ok <- packed(order, parcels, actor),
         waiting = in_state(order, [:packed]),
         :ok <- each(Enum.filter(waiting, &(&1.way == :sent)), :hand_over, actor) do
      if key == "shipped", do: :ok, else: arrived(order, actor)
    end
  end

  defp arrived(order, actor) do
    with :ok <- order |> in_state([:packed]) |> each(:give, actor, %{without_code: true}),
         do: order |> in_state(Shipment.on_the_road()) |> each(:arrive, actor)
  end

  defp packed(order, parcels, actor) do
    if order.lines |> Parcels.left(parcels) |> Enum.any?(fn {_id, units} -> units > 0 end) do
      Shipment
      |> Ash.Changeset.for_create(:pack, %{order_id: order.id}, scope(order, actor))
      |> Ash.create()
      |> done()
    else
      :ok
    end
  end

  defp in_state(order, states),
    do: order.id |> Follow.parcels(order.site_id) |> Enum.filter(&(&1.state in states))

  defp each(parcels, action, actor, input \\ %{}) do
    Enum.reduce_while(parcels, :ok, fn parcel, :ok ->
      case parcel |> Ash.update(input, [action: action] ++ scope(parcel, actor)) |> done() do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  defp scope(%{site_id: site_id}, actor),
    do: [tenant: site_id, actor: actor, authorize?: false, context: %{commerce_by_order: true}]

  defp done({:ok, _parcel}), do: :ok
  defp done({:error, error}), do: {:error, error}
end
