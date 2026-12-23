# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.ZoneTest do
  @moduledoc "The zones of a store, their countries and their rates: making, moving, deleting and bringing back."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue, only: [money_of: 2]
  import MishkaCommerce.Test.Delivery

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Delivery.Kinds

  setup do
    world =
      world()
      |> store(:kiln)
      |> person(:owner)
      |> zone(:home, ["US"])
      |> zone(:europe, ["DE", "FR"])

    %{world: world}
  end

  defp makes(world, facts),
    do:
      act(world, "makes a zone", &MishkaCommerce.create_shipping_zone(Map.new(facts), as(&1)),
        keep: :made
      )

  defp does(world, name, what, fun),
    do: act(world, what, &fun.(thing(&1, name), as(&1)), keep: name)

  defp takes_in(world, name, code),
    do: does(world, name, "takes #{code} in", &MishkaCommerce.take_country_in(&1, code, &2))

  defp lets_out(world, name, code),
    do: does(world, name, "lets #{code} out", &MishkaCommerce.let_country_out(&1, code, &2))

  defp in_zone(world, name) do
    id = thing(world, name).id
    held = Delivery.held(site_id(world))
    Enum.sort(for {code, %{id: ^id}} <- held, do: code)
  end

  describe "a zone" do
    test "has a name and a country of its own", %{world: world} do
      world
      |> makes(name: "Asia", countries: ["jp", "KR", "JP"])
      |> assert_ok()
      |> tap(&assert(in_zone(&1, :made) == ["JP", "KR"]))
      |> assert_announced("shipping", :created)
      |> makes(name: "Empty", countries: [])
      |> assert_refused("at least one country")
      |> makes(name: "Empty")
      |> assert_refused("at least one country")
      |> makes(name: " ", countries: ["BR"])
      |> assert_refused("required")
      |> makes(name: "Nowhere", countries: ["XX"])
      |> assert_refused("no country we know")
      |> makes(name: "Also Europe", countries: ["ES", "FR"])
      |> assert_refused("France is in the zone Europe already")
      |> tap(&refute(Map.has_key?(Delivery.held(site_id(&1)), "ES")))
    end

    test "the same country is in a zone of each store", %{world: world} do
      world
      |> store(:matcha)
      |> person(:owner)
      |> makes(name: "Europe", countries: ["DE"])
      |> assert_ok()
    end

    test "every other country can be one of them", %{world: world} do
      assert "BR" in Delivery.uncovered(site_id(world))
      world |> makes(name: "The rest", countries: ["*"]) |> assert_ok()
      assert Delivery.uncovered(site_id(world)) == []
    end

    test "is refused over a newer save", %{world: world} do
      opened = thing(world, :home)

      world
      |> does(:home, "renames it", &MishkaCommerce.rename_shipping_zone(&1, %{name: "Home"}, &2))
      |> assert_ok()
      |> act("renames the one it opened before", fn world ->
        MishkaCommerce.rename_shipping_zone(opened, %{name: "Mine"}, as(world))
      end)
      |> assert_refused()
    end
  end

  describe "a country" do
    test "comes in from no zone and from another one", %{world: world} do
      world = world |> takes_in(:europe, "ES") |> assert_ok()
      assert in_zone(world, :europe) == ["DE", "ES", "FR"]
      world = world |> takes_in(:home, "FR") |> assert_ok()
      assert {in_zone(world, :home), in_zone(world, :europe)} == {["FR", "US"], ["DE", "ES"]}
      world |> takes_in(:home, "FR") |> assert_ok()
      world |> takes_in(:home, "ZZ") |> assert_refused("no country we know")
    end

    test "goes, but the last one stays", %{world: world} do
      world = world |> lets_out(:europe, "FR") |> assert_ok()
      assert in_zone(world, :europe) == ["DE"]

      world
      |> lets_out(:europe, "DE")
      |> assert_refused("Germany is the only country of Europe")
      |> takes_in(:home, "DE")
      |> assert_refused("delete Europe on its own page first")
      |> lets_out(:home, "DE")
      |> assert_ok()

      assert in_zone(world, :europe) == ["DE"]
    end
  end

  describe "deleting" do
    test "gives its countries up, and the undo takes them back with the rates", %{world: world} do
      world = rate(world, :post, :europe)

      world =
        world
        |> does(:europe, "deletes it", &MishkaCommerce.remove_shipping_zone/2)
        |> assert_ok()

      assert in_zone(world, :europe) == []
      assert %{status: :no_zone} = offers(world, country: "DE")

      world =
        world
        |> does(:europe, "undoes it", &MishkaCommerce.restore_shipping_zone/2)
        |> assert_ok()

      assert in_zone(world, :europe) == ["DE", "FR"]
      assert [{"Post", "6.00"}] = prices(offers(world, country: "DE"))
    end

    test "is undone without the country another zone took meanwhile", %{world: world} do
      world = rate(world, :post, :europe)

      world =
        world
        |> does(:europe, "deletes it", &MishkaCommerce.remove_shipping_zone/2)
        |> takes_in(:home, "FR")
        |> assert_ok()

      back = MishkaCommerce.restore_shipping_zone!(thing(world, :europe), as(world))
      assert back.__metadata__.stayed_away == ["FR"]
      assert in_zone(world, :europe) == ["DE"]
      assert "FR" in in_zone(world, :home)
      assert [{"Post", "6.00"}] = prices(offers(world, country: "DE"))

      world
      |> thing(:europe, back)
      |> lets_out(:europe, "DE")
      |> assert_refused("Germany is the only country of Europe")
    end

    test "is not undone once other zones have all of its countries", %{world: world} do
      world
      |> does(:europe, "deletes it", &MishkaCommerce.remove_shipping_zone/2)
      |> takes_in(:home, "DE")
      |> takes_in(:home, "FR")
      |> assert_ok()
      |> does(:europe, "undoes it", &MishkaCommerce.restore_shipping_zone/2)
      |> assert_refused("Germany is in the zone Home already")
      |> tap(&assert(in_zone(&1, :europe) == []))
      |> takes_in(:europe, "ES")
      |> assert_refused("deleted meanwhile")
    end

    test "a paused zone keeps its countries", %{world: world} do
      world
      |> does(:europe, "pauses it", &MishkaCommerce.pause_shipping_zone/2)
      |> assert_ok()
      |> makes(name: "Another", countries: ["DE"])
      |> assert_refused("Europe already")
    end
  end

  describe "a rate" do
    defp adds(world, facts) do
      known = %{zone_id: thing(world, :home).id, name: "Post", takes: "3 to 5 days"}

      act(
        world,
        "adds a rate",
        &MishkaCommerce.create_shipping_rate(
          known |> Map.merge(Map.new(facts)) |> paid(&1),
          as(&1)
        ),
        keep: :added
      )
    end

    test "each field has its own limit, in words", %{world: world} do
      step = &%{"from" => &1, "price" => &2}

      for {facts, words} <- [
            {[name: ""], "required"},
            {[name: String.duplicate("a", 41)], "40"},
            {[takes: "soon"], "Say how long"},
            {[takes: "1.5 days"], "whole days"},
            {[price: "-0.01"], "cannot be below zero"},
            {[price: "99999.01"], "at most $99,999.00"},
            {[per_kg: "9999.01"], "at most"},
            {[free_from: "999999.01"], "at most"},
            {[kind: "nothing_known"], "a kind this store has on"},
            {[kind: "by_total"], "at least one cart amount"},
            {[kind: "by_total", steps: [step.("5", nil)]], "an amount of the cart and a price"},
            {[kind: "by_total", steps: [step.("0", "0.01")]], "more than 0"},
            {[kind: "by_total", steps: [step.("10.00", "1"), step.("9.00", "1")]],
             "above the one before"},
            {[kind: "by_total", steps: [step.("10", "1"), step.("10.00", "1")]], "above the one"},
            {[price: Amount.of("EUR", 6)], "in another currency than the store charges in"},
            {[zone_id: Ash.UUID.generate()], "Pick a zone"}
          ],
          do: world |> adds(facts) |> assert_refused(words)

      world |> adds(takes: "٣ أيام") |> assert_ok()
    end

    test "is of a zone of its own store", %{world: world} do
      id = thing(world, :home).id

      world
      |> store(:matcha)
      |> person(:owner)
      |> zone(:home, ["JP"])
      |> adds(zone_id: id)
      |> assert_refused("Pick a zone")
    end

    test "costs at most what its currency makes a large price" do
      for {currency, price, free_from, too_much} <- [
            {"IRR", 250_000_000, 5_000_000_000, 100_000_000_000_000},
            {"VND", 2_500_000, 50_000_000, 10_000_000_000},
            {"JPY", 120_000, 5_000_000, 1_000_000_000}
          ] do
        world =
          world()
          |> store(:shop, currency: currency)
          |> person(:owner)
          |> zone(:home, ["US"])
          |> adds(price: price, free_from: free_from)
          |> assert_ok()

        assert prices(offers(world, country: "US")) == [
                 {"Post", Amount.plain(money_of(world, price))}
               ]

        world |> adds(price: too_much) |> assert_refused("at most")
      end
    end

    test "is one of twenty in its zone", %{world: world} do
      world = Enum.reduce(1..20, world, &rate(&2, String.to_atom("way_#{&1}"), :home))

      world
      |> adds(name: "One more")
      |> assert_refused("at most 20 rates")
      |> adds(zone_id: thing(world, :europe).id)
      |> assert_ok()
    end

    test "keeps the store from another currency", %{world: world} do
      world = rate(world, :post, :home)

      world
      |> act("changes the currency", fn world ->
        MishkaCommerce.change_store_currency(profile(world), %{currency: "EUR"}, as(world))
      end)
      |> assert_refused()
    end

    test "says its price in words", %{world: world} do
      base = %{
        kind: "standard",
        currency: "USD",
        price: "6.00",
        per_kg: "0.00",
        free_from: "0.00",
        steps: []
      }

      for {facts, unit, words} <- [
            {%{}, :metric, "$6.00"},
            {%{price: "0.00"}, :metric, "Free"},
            {%{price: "0.00", free_from: "80.00"}, :metric, "Free"},
            {%{free_from: "80.00"}, :metric, "$6.00, free from $80.00"},
            {%{per_kg: "2.00"}, :metric, "$6.00 + $2.00 for each kg after the first"},
            {%{per_kg: "2.00"}, :imperial,
             "$6.00 + $2.00 for each 2.2 lb after the first 2.2 lb"},
            {%{
               kind: "by_total",
               steps: [%{"from" => "50.00", "price" => "0.00"}]
             }, :metric, "Free to $6.00, by what the cart comes to"}
          ] do
        said = base |> Map.merge(facts) |> paid(world) |> Kinds.words(unit)
        assert MishkaCmsCore.Test.Text.unmarked(said) == words
      end
    end

    test "keeps only what its kind uses", %{world: world} do
      world = rate(world, :post, :home, per_kg: "2.00")
      steps = paid(%{steps: [%{"from" => "50.00", "price" => "3.00"}]}, world).steps

      by_total =
        MishkaCommerce.update_shipping_rate!(
          thing(world, :post),
          %{kind: "by_total", steps: steps},
          as(world)
        )

      assert %{steps: ^steps} = by_total
      assert Money.zero?(by_total.per_kg)

      one_price =
        MishkaCommerce.update_shipping_rate!(by_total, %{kind: "standard"}, as(world))

      assert one_price.steps == []
      assert one_price.price == Amount.of("USD", 6)
    end

    test "goes back where it stood", %{world: world} do
      world = world |> rate(:post, :home) |> rate(:fast, :home)
      was = thing(world, :fast)
      now = MishkaCommerce.put_shipping_rate_first!(was, as(world))
      assert [%{name: "Fast"}, %{name: "Post"}] = offers(world).offers
      MishkaCommerce.put_shipping_rate_back!(now, %{position: was.position}, as(world))
      assert [%{name: "Post"}, %{name: "Fast"}] = offers(world).offers
    end
  end

  describe "what the store does itself" do
    test "the only pickup place stays, and a deleted one comes back", %{world: world} do
      gone = fn world, name ->
        does(world, name, "deletes it", &MishkaCommerce.remove_pickup_point/2)
      end

      world = world |> pickup(:studio) |> pickup(:kiosk)
      world = world |> gone.(:kiosk) |> assert_ok()
      world = world |> gone.(:studio) |> assert_refused("Studio is the only pickup place")

      world
      |> does(:kiosk, "undoes it", &MishkaCommerce.restore_pickup_point/2)
      |> assert_ok()
      |> gone.(:studio)
      |> assert_ok()
    end

    test "one box is the usual one", %{world: world} do
      world = world |> box(:small, 100) |> box(:large, 400)

      usual = fn ->
        for %{usual: true} = b <- MishkaCommerce.list_boxes!(as(world)), do: b.name
      end

      assert usual.() == ["Small"]
      MishkaCommerce.make_box_usual!(thing(world, :large), as(world))
      assert usual.() == ["Large"]
      gone = MishkaCommerce.remove_box!(refresh(world, :large) |> thing(:large), as(world))
      assert usual.() == []
      MishkaCommerce.restore_box!(gone, as(world))
      assert usual.() == ["Large"]
    end

    test "a box says its three sides with their unit", %{world: world} do
      adds = fn world, size ->
        facts = %{name: "Small", size: size, weight_grams: 100}
        act(world, "adds a box", &MishkaCommerce.create_box(facts, as(&1)), keep: :small)
      end

      world = world |> adds.("20 x 15 x 10 cm") |> assert_ok()
      assert %{length_mm: 200, width_mm: 150, height_mm: 100} = thing(world, :small)
      world |> adds.("20 x 15 x 10") |> assert_refused()
      world |> adds.("large") |> assert_refused()
    end

    test "its own delivery says to whom", %{world: world} do
      for {facts, words} <- [
            {%{by: :postcode}, "at least one postcode"},
            {%{postcodes: ["9"]}, "2 to 10 letters"},
            {%{postcodes: ["97214", "a_b!"]}, "A_B! is no postcode"},
            {%{postcodes: Enum.map(100..160, &to_string/1)}, "At most 60"},
            {%{by: :distance}, "required"},
            {%{by: :distance, distance: 101}, "less than or equal to"},
            {%{postcodes: ["97214"], price: Amount.of("USD", "99999.01")},
             "more than a delivery can cost"}
          ] do
        world
        |> act("delivers", &MishkaCommerce.create_local_delivery(facts, as(&1)))
        |> assert_refused(words)
      end

      world
      |> near()
      |> act("delivers twice", fn world ->
        MishkaCommerce.create_local_delivery(%{postcodes: ["97214"]}, as(world))
      end)
      |> assert_refused("already")
    end
  end

  describe "who may" do
    test "only a holder of the delivery's permission, in their own store", %{world: world} do
      make = %{name: "Asia", countries: ["JP"]}
      home = thing(world, :home)

      for who <- [
            person(world, :packer, ["admin:dashboard:commerce:order"]),
            person(world, :nobody, [])
          ] do
        who
        |> act("makes a zone", &MishkaCommerce.create_shipping_zone(make, as(&1)))
        |> assert_forbidden()

        assert MishkaCommerce.list_shipping_zones!(as(who)) == []
      end

      other = world |> store(:matcha) |> person(:owner)
      own = [tenant: home.site_id, actor: person(other)]
      assert {:error, %Ash.Error.Forbidden{}} = MishkaCommerce.pause_shipping_zone(home, own)
      assert {:error, _refused} = MishkaCommerce.create_shipping_zone(make, own)
      assert MishkaCommerce.list_shipping_zones!(as(other)) == []
    end

    test "a holder of it, and a master for the store they name", %{world: world} do
      make = &MishkaCommerce.create_shipping_zone(%{name: "Asia", countries: [&2]}, as(&1))

      world
      |> person(:keeper, ["admin:dashboard:commerce:delivery"])
      |> act("makes a zone", &make.(&1, "JP"))
      |> assert_ok()
      |> person(:master)
      |> act("makes a zone", &make.(&1, "KR"))
      |> assert_ok()
    end
  end
end
