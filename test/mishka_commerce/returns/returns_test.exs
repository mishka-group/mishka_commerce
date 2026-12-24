# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.ReturnsTest do
  @moduledoc "What comes back: who may ask for it and when, the way of a return, and the shelf."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue, only: [live: 2]
  import MishkaCommerce.Test.Mail, only: [letters: 2]
  import MishkaCommerce.Test.{Parcels, Returns}
  import MishkaCommerce.Test.Sales, only: [history: 2, moves: 3]
  import MishkaCommerce.Test.Stock, only: [assert_stock: 3, stocked: 3]

  alias MishkaCommerce.Delivery.Shipment
  alias MishkaCommerce.Events
  alias MishkaCommerce.Numbers.Needs
  alias MishkaCommerce.Returns.Reasons

  defp kiln do
    world()
    |> store(:kiln)
    |> person(:owner)
    |> live(:mug)
    |> live(:bowl)
    |> stocked(:mug, 10)
    |> stocked(:bowl, 10)
  end

  defp with_buyer(world \\ kiln()),
    do: world |> bought(:order, mug: 2, bowl: 1) |> arrives(:order)

  defp days_ago(world, days) do
    [parcel] = parcels(world, :order)
    at = DateTime.add(DateTime.utc_now(), -days, :day)
    Ash.Seed.update!(struct(Shipment, Map.from_struct(parcel)), %{delivered_at: at})
    world
  end

  test "what waits for an answer, or for the money, is under Needs you" do
    needs = fn world -> Map.new(Needs.of(person(world)), &{&1.id, &1.count}) end
    world = buyer_asks(with_buyer(), :back, :order, mug: 1)
    assert %{"returns_waiting-returns_asked" => 1} = needs.(world)

    world = world |> does_return(:approve, :back) |> does_return(:receive, :back)
    waits = needs.(world)
    assert %{"returns_waiting-returns_came" => 1} = waits
    refute is_map_key(waits, "returns_waiting-returns_asked")
  end

  describe "a buyer" do
    test "asks for pieces they have, and never for more of them than are left" do
      with_buyer()
      |> hear(Events.return_asked())
      |> buyer_asks(:one, :order, mug: 1)
      |> assert_ok()
      |> assert_told(Events.return_asked(), &(&1.return.wants == :money))
      |> assert_return(:one, state: :asked, asked_by: :buyer, items: "10.00", way_back: "label")
      |> buyer_asks(:two, :order, mug: 2)
      |> assert_refused("Only 1 of mug")
      |> buyer_asks(:two, :order, mug: 1)
      |> assert_ok()
      |> buyer_asks(:three, :order, mug: 1)
      |> assert_refused("All of mug")
    end

    test "gets the pieces of a declined return free again" do
      with_buyer()
      |> buyer_asks(:one, :order, bowl: 1)
      |> does_return(:decline, :one, %{decline_reason: "It was used."})
      |> assert_return(:one, state: :declined, decline_reason: "It was used.")
      |> buyer_asks(:two, :order, bowl: 1)
      |> assert_ok()
    end

    test "sends nothing back that did not arrive" do
      kiln()
      |> bought(:order, mug: 2)
      |> packs(:box, :order, pieces: [mug: 1])
      |> buyer_asks(:one, :order, mug: 1)
      |> assert_refused("does not have anything")
      |> does(:hand_over, :box)
      |> does(:arrive, :box)
      |> buyer_asks(:one, :order, mug: 2)
      |> assert_refused("Only 1 of mug")
    end

    test "is told why not outside the rules, and a person of the store may still take it" do
      world = with_buyer() |> days_ago(31)
      world = world |> buyer_asks(:one, :order, mug: 1) |> assert_refused("days")

      world
      |> setting("commerce.returns.days", 0)
      |> buyer_asks(:one, :order, mug: 1)
      |> assert_refused("takes nothing back")
      |> seller_asks(:one, :order, mug: 1)
      |> assert_ok()
      |> assert_return(:one, asked_by: :person, day: 31)
    end

    test "is offered what the store switched on" do
      with_buyer()
      |> setting("commerce.returns.credit", false)
      |> setting("commerce.returns.keep", false)
      |> buyer_asks(:one, :order, [mug: 1], wants: :credit)
      |> assert_refused("does not offer")
      |> buyer_asks(:one, :order, [mug: 1], way_back: "keep")
      |> assert_refused("ways")
      |> buyer_asks(:one, :order, [mug: 1], reason: "nobody.knows")
      |> assert_refused("reasons")
    end

    test "waits for nobody in a store that approves by itself" do
      with_buyer()
      |> setting("commerce.returns.approve", true)
      |> buyer_asks(:one, :order, mug: 1)
      |> assert_return(:one, state: :approved)
    end
  end

  describe "the way of a return" do
    test "goes from the yes to the shelf, and back while nothing is settled" do
      world =
        with_buyer()
        |> assert_stock(:mug, on_shelf: 8)
        |> buyer_asks(:one, :order, mug: 2)
        |> hear(Events.return_received())
        |> does_return(:receive, :one)
        |> assert_refused("waits for an answer")
        |> does_return(:approve, :one)
        |> does_return(:receive, :one)
        |> assert_ok()
        |> assert_told(Events.return_received())
        |> assert_stock(:mug, on_shelf: 10)
        |> does_return(:receive, :one)
        |> assert_refused("came back already")
        |> does_return(:not_received, :one)
        |> assert_stock(:mug, on_shelf: 8)
        |> does_return(:receive, :one)
        |> assert_stock(:mug, on_shelf: 10)
        |> does_return(:not_received, :one)
        |> does_return(:take_back_approval, :one)
        |> assert_return(:one, state: :asked, approved_at: nil)
        |> does_return(:decline, :one, %{decline_reason: "It was used."})

      assert [%{once: _return}] = letters(world, "retno")
      assert Enum.count(letters(world, "retok")) == 1

      said = for %{kind: :return, facts: %{"what" => what}} <- history(world, :order), do: what

      assert said ==
               ~w(asked approved came_back not_back came_back not_back unapproved declined)
    end

    test "writes off what was broken" do
      with_buyer()
      |> buyer_asks(:one, :order, [mug: 1], reason: "faulty")
      |> does_return(:approve, :one)
      |> does_return(:receive, :one, %{restock: true})
      |> assert_return(:one, state: :received, restocked: false, faulty: true)
      |> assert_stock(:mug, on_shelf: 8)
    end

    test "waits for nothing to arrive when the buyer keeps it" do
      with_buyer()
      |> buyer_asks(:one, :order, [mug: 1], way_back: "keep")
      |> does_return(:approve, :one)
      |> assert_return(:one, state: :received, restocked: false)
      |> does_return(:not_received, :one)
      |> assert_refused("Nothing had to come back")
      |> does_return(:take_back_approval, :one)
      |> assert_return(:one, state: :asked)
    end

    test "is stopped by a plugin, with its sentence" do
      with_buyer()
      |> buyer_asks(:one, :order, mug: 1)
      |> answer(Events.return_before_accept(), fn _payload -> {:refuse, "Ask the workshop."} end)
      |> does_return(:approve, :one)
      |> assert_refused("Ask the workshop.")
      |> assert_return(:one, state: :asked)
    end

    test "is of one store, and of who may see to returns" do
      world = with_buyer() |> buyer_asks(:one, :order, mug: 1)

      world
      |> person(:clerk, ["admin:dashboard:commerce:order"])
      |> does_return(:approve, :one)
      |> assert_forbidden()
      |> person(:returns, ["admin:dashboard:commerce:return"])
      |> does_return(:approve, :one)
      |> assert_ok()
      |> does_return(:receive, :one)
      |> settles(:one)
      |> assert_forbidden()
    end
  end

  test "an order taken along in the shop comes back too" do
    kiln()
    |> bought(:order, [mug: 1], delivery: nil, ship_to: nil)
    |> moves(:order, "delivered")
    |> seller_asks(:one, :order, [mug: 1], way_back: "shop")
    |> assert_ok()
  end

  describe "the reasons" do
    test "are called as the store calls them, with its own among them" do
      world = kiln()
      site_id = site_id(world)
      as = as(world)

      MishkaCommerce.say_return_reason!("mistake", %{label: "Wrong one", colour: "#AA3300"}, as)
      MishkaCommerce.say_return_reason!("too_late", %{hidden: true}, as)
      MishkaCommerce.add_return_reason!(%{label: "It is chipped", faulty: true}, as)

      reasons = Reasons.all(site_id)
      assert %{label: "Wrong one", colour: "#AA3300"} = Enum.find(reasons, &(&1.key == "mistake"))
      refute Enum.any?(reasons, &(&1.key == "too_late"))
      assert %{own: true, faulty: true} = Enum.find(reasons, &(&1.label == "It is chipped"))
      other = world |> store(:other) |> site_id()
      refute Enum.any?(Reasons.all(other), & &1.own)
    end
  end
end
