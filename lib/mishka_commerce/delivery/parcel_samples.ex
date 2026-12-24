# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.ParcelSamples do
  @moduledoc """
  The parcels of the orders of a sample store (`MishkaCommerce.Orders.Samples`), so the page Fulfilment and the page Orders say the same of each. An order that is packed, on its
  way or delivered has one parcel with all of it, and one that is sent in parts has two: the first is on its way and the other waits.

  The courier of each store is made up. One parcel of the first store has not been heard of for a while, so the page has something to say.
  """

  require Ash.Query

  alias MishkaCommerce.Delivery.{Box, Shipment, ShipmentLine, TrackingEvent}
  alias MishkaCommerce.Orders.OrderLine

  @couriers %{
    "kiln" => {"Fast Post", "FP"},
    "matcha" => {"Blue Van", "BV"},
    "dar" => {"Desert Express", "DX"}
  }
  @road 2
  @quiet 4

  @doc "Writes the parcels of `order`, whose `way` is the steps it reached and when, `[{step, at}]`."
  @spec of(struct(), [{map(), DateTime.t()}], map(), map()) :: :ok
  def of(%{state: :ended}, _way, _row, _sample), do: :ok

  def of(%{id: id, site_id: site_id} = order, way, row, sample) do
    lines =
      OrderLine
      |> Ash.Query.filter(order_id == ^id and delivered)
      |> Ash.Query.sort(position: :asc)
      |> Ash.read!(tenant: site_id, authorize?: false)

    case Map.new(way, fn {%{key: key}, at} -> {key, at} end) do
      %{"packed" => _at} = at when lines != [] ->
        lines |> parted(row) |> Enum.each(&parcel(&1, order, at, sample))

      _not_packed ->
        :ok
    end
  end

  defp parted([first | [_ | _] = rest], %{"fulfilment" => "part"}),
    do: [{1, [first], :gone}, {2, rest, :waits}]

  defp parted(lines, _whole), do: [{1, lines, nil}]

  defp parcel({part, lines, how}, order, at, %{store: %{key: store}} = sample) do
    box = box(order.site_id)
    there = at["delivered"]
    left = left(how, at)

    facts =
      if order.delivery["pickup_point_id"],
        do: fetched(there),
        else: sent(Map.fetch!(@couriers, store), order, part, left)

    parcel =
      seeded(
        Shipment,
        order,
        Map.merge(facts, %{
          part: part,
          box_id: box && box.id,
          box_name: box && box.name,
          weight_grams: weight(lines, box),
          packed_at: at["packed"],
          packed_by_id: sample.actor.id
        })
        |> Map.merge(stands(left || there, there))
      )

    for {line, place} <- Enum.with_index(lines), do: line(parcel, order, line, place)
    scans(parcel, order, sample)
  end

  defp left(:gone, at), do: DateTime.add(at["packed"], 2, :hour)
  defp left(_whole, at), do: at["shipped"]

  defp fetched(nil), do: %{way: :pickup, code: "4711"}
  defp fetched(_there), do: %{way: :pickup}

  defp sent({courier, _letters}, order, _part, nil),
    do: %{way: :sent, carrier_name: courier, service: order.delivery["name"]}

  defp sent({_courier, letters} = theirs, order, part, left) do
    theirs
    |> sent(order, part, nil)
    |> Map.merge(%{
      tracking_number: "#{letters}#{digits(order.number)}#{part}",
      expected_at: DateTime.add(left, @road + 1, :day)
    })
  end

  defp stands(nil, _there), do: %{state: :packed}

  defp stands(left, nil) do
    quiet_from = DateTime.add(left, @quiet, :day)
    gone = %{state: :on_its_way, handed_at: left, seen_at: left}
    Map.merge(gone, %{quiet_from: quiet_from, off_the_shelf: true})
  end

  defp stands(left, there),
    do: %{
      state: :delivered,
      handed_at: left,
      delivered_at: there,
      seen_at: there,
      off_the_shelf: true
    }

  defp digits(number), do: String.replace(number, ~r/\D/, "")

  defp weight(lines, box) do
    grams = Enum.sum_by(lines, &((&1.weight_grams || 0) * &1.quantity))
    if grams > 0, do: grams + ((box && box.weight_grams) || 0)
  end

  defp box(site_id) do
    Box
    |> Ash.Query.sort(usual: :desc, name: :asc)
    |> Ash.Query.limit(1)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end

  defp line(parcel, order, line, place) do
    seeded(ShipmentLine, order, %{
      shipment_id: parcel.id,
      order_line_id: line.id,
      variant_id: line.variant_id,
      position: place,
      quantity: line.quantity,
      name: line.name,
      variant_name: line.variant_name,
      sku: line.sku,
      look: line.look
    })
  end

  defp scans(%{handed_at: handed, delivered_at: there} = parcel, order, sample) do
    who = %{by: :person, actor_id: sample.actor.id}
    scan(parcel, order, :packed, parcel.packed_at, who)

    cond do
      parcel.way == :pickup and there ->
        scan(parcel, order, :given, there, who)

      handed && there ->
        middle = DateTime.add(handed, div(DateTime.diff(there, handed), 2))
        scan(parcel, order, :picked_up, handed, who)
        scan(parcel, order, :moving, middle, %{by: :courier})
        scan(parcel, order, :delivered, there, %{by: :courier})

      handed ->
        scan(parcel, order, :picked_up, handed, who)

      true ->
        :ok
    end
  end

  defp scan(parcel, order, kind, at, about) do
    row = Map.merge(about, %{shipment_id: parcel.id, kind: kind, at: at, key: "sample:#{kind}"})
    seeded(TrackingEvent, order, row)
    :ok
  end

  defp seeded(resource, %{site_id: site_id, test: test} = order, row) do
    row = Map.put(row, :site_id, site_id)

    row =
      if resource == Shipment, do: Map.merge(row, %{order_id: order.id, test: test}), else: row

    Ash.Seed.seed!(resource, row, tenant: site_id)
  end
end
