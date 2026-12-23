# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Samples do
  @moduledoc """
  How a sample store (`MishkaCommerce.Dev.Samples`) delivers: its zones and rates, its pickup places, its own delivery
  and the four boxes of the design. Each is made through its own action, as the store's owner, and known again by its
  name. Only a store with no box gets the four, so one that was deleted stays deleted.
  """

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Delivery.{Box, PickupPoint, ShippingZone}
  alias MishkaCommerce.Dev.{Sample, Samples}

  @ready %{"1h" => :hour, "2h" => :two_hours, "4h" => :four_hours, "day" => :next_day}
  @arrives %{"same" => :same, "next" => :next, "pick" => :pick}
  @areas %{"postcode" => :postcode, "distance" => :distance}
  @boxes [
    {"Small box", "20 × 15 × 10 cm", 120, nil},
    {"Mailer, padded", "26 × 18 × 4 cm", 40, "mail"},
    {"Medium box", "30 × 22 × 15 cm", 210, nil},
    {"Large box, double wall", "40 × 30 × 25 cm", 420, nil}
  ]

  @doc "Makes what the store has not yet."
  @spec run(Sample.t()) :: Samples.filled()
  def run(%Sample{site_id: site_id, actor: actor, store: %{currency: currency}} = sample) do
    scope = [tenant: site_id, actor: actor]
    boxes(scope)
    local(Samples.rows(sample, "delivery.local"), currency, scope)

    Samples.fill(sample, "delivery.pickup", PickupPoint, {"name", :name}, &pickup(&1, scope))

    Samples.fill(
      sample,
      "delivery.zones",
      ShippingZone,
      {"name", :name},
      &zone(&1, currency, scope)
    )
  end

  defp boxes([tenant: site_id, actor: _owner] = scope) do
    if not Ash.exists?(Box, tenant: site_id, authorize?: false) do
      for {name, size, grams, icon} <- @boxes do
        box = %{name: name, size: size, weight_grams: grams, icon: icon}
        MishkaCommerce.create_box!(box, scope)
      end
    end
  end

  defp local(row, currency, scope) do
    if is_nil(MishkaCommerce.local_delivery!(scope)) do
      made =
        MishkaCommerce.create_local_delivery!(
          %{
            by: Map.fetch!(@areas, row["by"]),
            postcodes: row["postcodes"],
            distance: row["km"],
            price: Amount.of(currency, row["price"]),
            smallest: Amount.of(currency, row["smallest"]),
            arrives: Map.fetch!(@arrives, row["takes"])
          },
          scope
        )

      if not row["on"], do: MishkaCommerce.withhold_local_delivery!(made, scope)
    end
  end

  defp pickup(row, scope) do
    row
    |> Map.take(["name", "address", "hours"])
    |> Map.put("ready_in", Map.fetch!(@ready, row["ready_in"]))
    |> MishkaCommerce.create_pickup_point!(scope)
  end

  defp zone(%{"name" => name, "countries" => countries, "rates" => rates}, currency, scope) do
    zone = MishkaCommerce.create_shipping_zone!(%{name: name, countries: countries}, scope)

    Enum.each(rates, fn row ->
      MishkaCommerce.create_shipping_rate!(
        %{
          zone_id: zone.id,
          name: row["name"],
          takes: row["takes"],
          price: Amount.of(currency, row["price"]),
          per_kg: Amount.of(currency, row["per_kg"]),
          free_from: Amount.of(currency, row["free_from"] || 0)
        },
        scope
      )
    end)
  end
end
