# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.LabelsTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Catalogue, Delivery, Parcels}
  import MishkaCommerce.Test.Stock, except: [ship: 4]

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Delivery.{Couriers, Shipment}
  alias MishkaCommerce.Events

  @picked %{key: "carrier:test.any_courier:ground", kind: "carrier", name: "Ground"}

  defp kiln(answers) do
    world()
    |> store(:kiln)
    |> courier(answers)
    |> person(:owner)
    |> live(:mug)
    |> stocked(:mug, 10)
    |> person(:packer)
  end

  defp makes(test \\ self()) do
    fn
      {:label, wanted} ->
        send(test, {:asked, wanted})
        {:ok, %{ref: "lb_1", number: "FP 123", cost: Amount.of("USD", "7.10")}}

      {:paper, %{ref: "lb_1"}} ->
        {:ok, %{type: "application/pdf", body: "%PDF-1"}}

      {:scans, _parcel} ->
        {:ok, []}

      _request ->
        {:ok, [%{service: "ground", name: "Ground", price: Amount.of("USD", "7.10")}]}
    end
  end

  test "a label is bought for what is in the parcel, and its number is written" do
    world =
      makes()
      |> kiln()
      |> bought(:order, mug: 1)
      |> packs(:first, :order, weight_grams: 900)
      |> does(:buy_label, :first, %{from: "test.any_courier", service: "ground"})
      |> assert_ok()

    %{id: id} = thing(world, :first)
    assert_receive {:asked, %{reference: ^id, service: "ground", request: %{weight_grams: 900}}}

    assert %{
             tracking_number: "FP123",
             tracking_url: "https://courier.example/FP%20123",
             label_ref: "lb_1",
             carrier_name: "Any courier"
           } = parcel(world, :first)

    assert {:ok, %{type: "application/pdf"}} = world |> parcel(:first) |> Couriers.paper()

    world
    |> does(:buy_label, :first, %{from: "test.any_courier", service: "ground"})
    |> assert_refused("bought already")

    refute_received {:asked, _twice}
  end

  test "a plugin may refuse it before the courier hears a word" do
    makes()
    |> kiln()
    |> answer(Events.shipment_before_label(), fn _asked -> {:refuse, "The van is full today."} end)
    |> bought(:order, mug: 1)
    |> packs(:first, :order)
    |> does(:buy_label, :first, %{from: "test.any_courier", service: "ground"})
    |> assert_refused("The van is full today.")

    refute_received {:asked, _wanted}
  end

  test "a job buys the one the buyer picked, and keeps why it could not" do
    world =
      makes()
      |> kiln()
      |> bought(:order, [mug: 1], delivery: @picked)
      |> packs(:first, :order)
      |> does(:want_label, :first)
      |> assert_ok()

    AshOban.Test.schedule_and_run_triggers({Shipment, :buy_wanted})
    assert_receive {:asked, %{service: "ground"}}
    assert %{label_ref: "lb_1", label_wanted_at: nil} = parcel(world, :first)

    world =
      fn
        {:label, _wanted} -> {:error, "The address is not known here."}
        _another -> {:ok, []}
      end
      |> kiln()
      |> bought(:order, [mug: 1], delivery: @picked)
      |> packs(:first, :order)
      |> does(:want_label, :first)

    AshOban.Test.schedule_and_run_triggers({Shipment, :buy_wanted})

    assert %{
             label_ref: nil,
             label_wanted_at: nil,
             label_trouble: "The address is not known here."
           } =
             parcel(world, :first)
  end

  test "a parcel that is fetched and a test never buy one" do
    pickup = %{
      key: "pickup:0190a5b0-0000-7000-8000-000000000001",
      name: "Pick up",
      pickup_point_id: "0190a5b0-0000-7000-8000-000000000001"
    }

    world = kiln(makes())

    world
    |> bought(:order, [mug: 1], delivery: pickup)
    |> packs(:first, :order)
    |> does(:buy_label, :first, %{from: "test.any_courier", service: "ground"})
    |> assert_refused("The buyer fetches this one")

    world = bought(world, :trial, mug: 1)
    trial = Ash.Seed.update!(thing(world, :trial), %{test: true}, tenant: site_id(world))

    world
    |> thing(:trial, trial)
    |> packs(:second, :trial)
    |> does(:buy_label, :second, %{from: "test.any_courier", service: "ground"})
    |> assert_refused("A test order buys no label.")

    refute_received {:asked, _wanted}
  end

  test "who only packs sees no price of a label, and asks for a signature by the settings of the store" do
    world =
      makes()
      |> kiln()
      |> setting("commerce.delivery.signature", true)
      |> setting("commerce.delivery.signature_from", 1)
      |> bought(:order, mug: 1)
      |> packs(:first, :order)
      |> does(:buy_label, :first, %{from: "test.any_courier", service: "ground"})

    assert_receive {:asked, %{signature: true}}
    %{id: id} = thing(world, :first)

    assert %{label_cost: %Ash.ForbiddenField{}} =
             MishkaCommerce.get_parcel!(
               id,
               as(person(world, :hands, ["admin:dashboard:commerce:delivery"]))
             )
  end
end
