# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.SamplesTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Delivery

  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Dev.{Sample, Samples}

  defp filled(name) do
    world = world() |> store(name) |> person(:owner)

    sample = %Sample{
      site_id: site_id(world),
      store: Samples.store(to_string(name)),
      people: %{},
      actor: person(world),
      now: DateTime.utc_now(),
      progress: fn _line -> :ok end
    }

    {world, sample, Delivery.Samples.run(sample)}
  end

  for name <- [:kiln, :matcha, :dar] do
    test "#{name} delivers as in the design, and a second run makes nothing twice" do
      {world, sample, filled} = filled(unquote(name))
      rows = Samples.rows(sample, "delivery.zones")
      assert filled == %{made: length(rows), kept: 0}
      assert Delivery.Samples.run(sample) == %{made: 0, kept: length(rows)}

      zones = MishkaCommerce.list_shipping_zones!([load: [:rates, :countries]] ++ as(world))
      assert Enum.map(zones, & &1.name) |> Enum.sort() == Enum.sort(Enum.map(rows, & &1["name"]))
      assert Enum.sum_by(zones, &length(&1.rates)) == Enum.sum_by(rows, &length(&1["rates"]))

      assert [%{usual: true, name: "Small box"}] =
               Enum.filter(MishkaCommerce.list_boxes!(as(world)), & &1.usual)

      assert Delivery.ready(site_id(world)) == :ok
    end
  end

  test "a cart of each store costs what the board says" do
    {kiln, _sample, _filled} = filled(:kiln)

    assert [
             {"Standard post", "6.00"},
             {"Express courier", "18.00"},
             {"Pick up at The studio", "0.00"}
           ] =
             prices(offers(kiln, country: "US", weight_grams: 1_100))

    assert [{"Standard post", "0.00"}, {"Express courier", "18.00"} | _pickup] =
             prices(offers(kiln, country: "US", subtotal: "80"))

    assert [{"International, by weight", "42.00"}] =
             prices(offers(kiln, country: "DE", weight_grams: 3_400))

    {matcha, _sample, _filled} = filled(:matcha)

    assert [
             {"Standard parcel", "600"},
             {"Local delivery", "500"},
             {"Pick up at Teramachi shop", "0"}
           ] =
             prices(offers(matcha, country: "JP", postcode: "6040931", subtotal: "4800"))

    {dar, _sample, _filled} = filled(:dar)
    assert %{status: :no_zone, offers: []} = offers(dar, country: "EG")
  end
end
