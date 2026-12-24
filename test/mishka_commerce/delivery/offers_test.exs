# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.OffersTest do
  @moduledoc "What a cart may choose, and what each costs: the one call of the checkout and of \"Try a cart\"."

  use MishkaCommerce.Test.Case, async: true

  import ExUnit.CaptureLog
  import MishkaCmsCore.Test.Text, only: [unmarked: 1]
  import MishkaCommerce.Test.Delivery
  import MishkaCommerce.Test.Sales, only: [in_money: 2]

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Delivery.{Answer, Request}

  setup do
    %{world: world() |> store(:kiln) |> person(:owner) |> zone(:here, ["US"])}
  end

  describe "a rate of the zone" do
    test "for a light, a heavy and a large order", %{world: world} do
      world =
        rate(world, :post, :here, price: "6.00", per_kg: "2.00", free_from: "80.00")

      for {facts, price} <- [
            {[weight_grams: 200], "6.00"},
            {[weight_grams: 1_000], "6.00"},
            {[weight_grams: 1_001], "8.00"},
            {[weight_grams: 5_000], "14.00"},
            {[weight_grams: 5_000, subtotal: "79.99"], "14.00"},
            {[weight_grams: 5_000, subtotal: "80.00"], "0.00"}
          ] do
        assert [{"Post", ^price}] = prices(offers(world, [country: "US"] ++ facts))
      end
    end

    test "by what the cart comes to", %{world: world} do
      steps = [
        %{"from" => "30.00", "price" => "4.00"},
        %{"from" => "60.00", "price" => "1.00"}
      ]

      world = rate(world, :post, :here, kind: "by_total", price: "9.00", steps: steps)

      for {cart, price} <- [
            {"0", "9.00"},
            {"29.99", "9.00"},
            {"30", "4.00"},
            {"59.99", "4.00"},
            {"60.00", "1.00"}
          ] do
        assert [{"Post", ^price}] = prices(offers(world, subtotal: cart))
      end
    end

    test "the usual box adds its weight, another one does not", %{world: world} do
      world =
        world
        |> rate(:post, :here, price: "6.00", per_kg: "2.00")
        |> box(:small, 100)
        |> box(:heavy, 15_000)

      assert [{"Post", "6.00"}] = prices(offers(world, weight_grams: 900))
      assert [{"Post", "8.00"}] = prices(offers(world, weight_grams: 901))
    end

    test "is in the currency of the store" do
      world =
        world()
        |> store(:matcha)
        |> person(:owner)
        |> zone(:here, ["JP"])
        |> rate(:post, :here, price: "600")

      assert %{currency: "JPY", offers: [%{price: %Money{currency: :JPY}}]} = offers(world)
      assert prices(offers(world)) == [{"Post", "600"}]
    end

    test "one that is not offered, deleted or in a paused zone is not there", %{world: world} do
      world = world |> rate(:post, :here) |> rate(:fast, :here, offered: false)
      assert %{status: :offered, offers: [%{name: "Post"}]} = offers(world)

      MishkaCommerce.remove_shipping_rate!(thing(world, :post), as(world))
      assert %{status: :no_rate, offers: [], zone: %{name: "Here"}} = offers(world)

      MishkaCommerce.pause_shipping_zone!(thing(world, :here), as(world))
      assert %{status: :zone_paused, offers: []} = offers(world)
    end

    test "they stand in the seller's order, and the first is picked", %{world: world} do
      world = world |> rate(:post, :here) |> rate(:fast, :here) |> rate(:slow, :here)
      assert ["Post", "Fast", "Slow"] = Enum.map(offers(world).offers, & &1.name)
      MishkaCommerce.put_shipping_rate_first!(thing(world, :slow), as(world))
      assert ["Slow", "Post", "Fast"] = Enum.map(offers(world).offers, & &1.name)
    end
  end

  describe "where it goes" do
    test "a country in no zone has nothing, unless a zone takes every other one", %{world: world} do
      world = rate(world, :post, :here)
      assert %{status: :no_zone, zone: nil, offers: []} = answer = offers(world, country: "BR")
      assert unmarked(Delivery.why_none(answer)) == "We do not deliver to Brazil yet."

      world = world |> zone(:rest, ["*"]) |> rate(:sea, :rest)
      assert [%{name: "Sea"}] = offers(world, country: "BR").offers
      assert [%{name: "Post"}] = offers(world, country: "US").offers
    end

    test "with no address it is an estimate for a buyer at home", %{world: world} do
      world = rate(world, :post, :here)
      assert %{estimate: true, country: "US", offers: [_post]} = offers(world)
      assert %{estimate: false} = offers(world, country: "us")
    end

    test "nothing to send asks for no delivery", %{world: world} do
      line = %{quantity: 1, unit: "9.00", delivered: false}
      world = rate(world, :post, :here)
      assert %{status: :nothing_to_send, offers: []} = offers(world, lines: [line])
    end

    test "the lines of a cart make its sums", %{world: world} do
      {:ok, request} =
        world
        |> facts(
          lines: [
            %{quantity: 2, unit: "24.00", discount: "3.00", weight_grams: 350},
            %{quantity: 1, unit: "9.00", delivered: false, weight_grams: 90}
          ]
        )
        |> Request.builder()

      assert %{items: 2, subtotal: subtotal, weight_grams: 700} = request
      assert subtotal == Amount.of("USD", 54)
    end

    test "a site that is no store is told so" do
      facts = %{site_id: Ash.UUID.generate(), items: 1}
      assert {:error, :not_a_store} = Delivery.offers(facts)
      assert {:error, _wrong} = Delivery.offers(%{items: 1})
    end
  end

  describe "near the shop" do
    test "a postcode of the list, however it is typed", %{world: world} do
      world = near(world, postcodes: ["d02, 97214", "97214"], smallest: "30")
      assert thing(world, :local).postcodes == ["D02", "97214"]

      for code <- ["97214", " 97214-1234", "D02 AF30", "d02af30"] do
        assert [{"Local delivery", "5.00"}] = prices(offers(world, country: "US", postcode: code))
      end

      answer = offers(world, country: "US", postcode: "10001")
      assert %{offers: [], left_out: [%{why: :outside}]} = answer
    end

    test "before there is a postcode it says what it depends on", %{world: world} do
      assert %{offers: [%{key: "local", depends_on: :postcode}]} = world |> near() |> offers()
    end

    test "below the smallest order it is left out, with the amount", %{world: world} do
      world = near(world, smallest: "50.00")

      at = [country: "US", postcode: "97214"]

      assert %{offers: [], left_out: [%{why: :below_smallest, smallest: smallest}]} =
               offers(world, [subtotal: "9.00"] ++ at)

      assert smallest == Amount.of("USD", 50)
      assert %{offers: [_local]} = offers(world, [subtotal: "50"] ++ at)
      assert %{offers: [_local]} = offers(world, [subtotal: "100.00"] ++ at)
    end

    test "a distance counts for a caller that knows it", %{world: world} do
      world = near(world, by: :distance, distance: 5)
      assert %{offers: [], left_out: [%{why: :not_measured}]} = offers(world)
      at = [country: "US", postcode: "97214"]
      assert %{offers: [%{key: "local", depends_on: nil}]} = offers(world, [distance: 5] ++ at)
      assert %{offers: []} = offers(world, [distance: 5.1] ++ at)
      assert %{offers: []} = offers(world, at)
    end

    test "pickup and the own delivery are for a buyer at home", %{world: world} do
      world = world |> zone(:north, ["CA"]) |> rate(:post, :north) |> near() |> pickup(:studio)

      assert [{"Local delivery", "5.00"}, {"Pick up at Studio", "0.00"}] = prices(offers(world))
      assert [{"Post", "6.00"}] = prices(offers(world, country: "CA"))

      world = setting(world, Delivery.key(:pickup), false)
      MishkaCommerce.withhold_local_delivery!(thing(world, :local), as(world))
      assert %{status: :no_rate, offers: []} = offers(world)
    end
  end

  describe "a courier" do
    @good %{
      service: "air",
      name: "By air",
      takes: "1 day",
      price: %{amount: "19.00", currency: "USD"}
    }

    test "that answers stands beside the store's own rates", %{world: world} do
      test = self()

      world =
        world
        |> rate(:post, :here)
        |> box(:small, 100)
        |> courier(fn request ->
          send(test, {:asked, request})
          {:ok, [@good]}
        end)

      assert [{"Post", "6.00"}, {"By air", "19.00"}] =
               prices(offers(world, country: "US", postcode: "97214"))

      assert_received {:asked,
                       %{weight_grams: 600, currency: "USD", country: "US", postcode: "97214"}}

      world = setting(world, Delivery.key(:live_prices), false)
      assert [{"Post", "6.00"}] = prices(offers(world, country: "US"))
      refute_received {:asked, _request}
    end

    test "that fails in any way is left out, and shows no price", %{world: world} do
      world = rate(world, :post, :here)

      for {fun, why} <- [
            {fn _request -> raise "the account 4242 is closed" end, :failed},
            {fn _request -> exit(:gone) end, :failed},
            {fn _request -> {:error, "No parcel to this place."} end, :refused},
            {fn _request -> {:ok, [%{@good | price: 19.0}]} end, :wrong_answer},
            {fn _request -> {:ok, [%{@good | price: %{amount: "-0.01", currency: "USD"}}]} end,
             :wrong_answer},
            {fn _request -> {:ok, [%{@good | price: nil}]} end, :wrong_answer},
            {fn _request -> {:ok, [%{@good | price: Amount.of("EUR", 19)}]} end, :wrong_answer},
            {fn _request -> {:ok, [@good, @good]} end, :wrong_answer},
            {fn _request -> {:ok, [@good, %{name: "Half"}]} end, :wrong_answer},
            {fn _request -> :surprise end, :wrong_answer}
          ] do
        world = courier(world, fun)

        log =
          capture_log(fn ->
            assert %{status: :offered, offers: [%{name: "Post"}], left_out: [left]} =
                     offers(world, country: "US")

            assert %{name: "Any courier", why: ^why} = left
          end)

        refute log =~ "4242"
      end
    end

    test "that is slow does not hold the others up", %{world: world} do
      world =
        world
        |> own_rate(:bike, :here, fn _request -> {:ok, Amount.of("USD", 3)} end)
        |> courier(fn _request -> Process.sleep(:infinity) end)

      answer = offers(world, [country: "US"], limit: 200)
      assert prices(answer) == [{"Bike", "3.00"}]
      assert [%{name: "Any courier", why: :slow}] = answer.left_out
    end

    test "reaches only where the store delivers", %{world: world} do
      world = courier(world, fn _request -> flunk("asked for a country in no zone") end)
      assert %{status: :no_zone, offers: [], left_out: []} = offers(world, country: "BR")
    end

    test "of another store is not asked", %{world: world} do
      world = courier(world, fn _request -> {:ok, [@good]} end)

      other = world |> store(:other) |> person(:owner) |> zone(:here, ["US"])
      other = other |> rate(:post, :here) |> setting(Delivery.key(:live_prices), true)
      assert [{"Post", "6.00"}] = prices(offers(other, country: "US"))
    end
  end

  describe "a rate of a plugin" do
    test "costs what it says, and is not there for a cart it does not take", %{world: world} do
      world =
        own_rate(world, :bike, :here, fn
          %{items: 1} -> {:ok, Amount.of("USD", 3)}
          _more -> :none
        end)

      assert [{"Bike", "3.00"}] = prices(offers(world))
      assert %{offers: [], left_out: [], status: :no_rate} = offers(world, items: 2)
    end

    test "that raises or answers no amount is left out, the others stay", %{world: world} do
      world = rate(world, :post, :here)

      for {fun, why} <- [
            {fn _request -> raise "no" end, :failed},
            {fn _request -> {:ok, "300"} end, :wrong_answer},
            {fn _request -> {:ok, 300} end, :wrong_answer},
            {fn _request -> {:ok, Amount.of("EUR", 3)} end, :wrong_answer},
            {fn _request -> {:ok, Money.new(:USD, Decimal.new("3.005"))} end, :wrong_answer},
            {fn _request -> {:ok, Amount.of("USD", -3)} end, :wrong_answer},
            {fn _request -> nil end, :wrong_answer}
          ] do
        world = own_rate(world, :bike, :here, fun)

        capture_log(fn ->
          answer = offers(world)
          assert [%{name: "Bike", why: ^why}] = answer.left_out
          assert prices(answer) == [{"Post", "6.00"}]
          MishkaCommerce.remove_shipping_rate!(thing(world, :bike), as(world))
        end)
      end
    end

    test "is not offered once its plugin is off", %{world: world} do
      world = own_rate(world, :bike, :here, fn _request -> {:ok, Amount.of("USD", 3)} end)
      switch(world, "test.any_rate", false)
      assert %{offers: [], left_out: [%{why: :off}]} = offers(world)
    end
  end

  describe "what was picked" do
    test "is worked out again, and refused once it is gone", %{world: world} do
      world = world |> rate(:post, :here) |> rate(:fast, :here, price: "18.00")
      key = "rate:" <> thing(world, :fast).id
      facts = facts(world, country: "US")

      seen = [seen: Amount.of("USD", 18)]
      assert {:ok, %{name: "Fast", price: price}} = Delivery.choose(facts, key, seen)
      assert price == Amount.of("USD", "18.00")
      assert {:ok, %{name: "Fast"}} = Delivery.choose(facts, key, seen: nil)

      MishkaCommerce.withhold_shipping_rate!(thing(world, :fast), as(world))

      assert {:refuse, "This way of delivery is not offered" <> _} =
               Delivery.choose(facts, key, seen)

      assert {:refuse, sentence} = Delivery.choose(%{facts | country: "BR"}, key, seen)
      assert unmarked(sentence) == "We do not deliver to Brazil yet."
    end

    test "fits the snapshot of a cart, and a snapshot asks for itself", %{world: world} do
      world = pickup(world, :studio)
      id = thing(world, :studio).id
      facts = facts(world, country: "US")
      assert {:ok, offer} = Delivery.choose(facts, "pickup:" <> id, seen: Money.zero(:USD))

      cart =
        Map.merge(Answer.to_snapshot(offer), %{
          currency: "USD",
          ship_to: %{country: "US", postcode: "97214"},
          lines: [
            %{
              reference: "one",
              name: "Mug",
              quantity: 2,
              unit: "24.00",
              total: "48.00",
              weight_grams: 350
            }
          ],
          items: "48.00",
          total: "48.00"
        })
        |> in_money("USD")

      assert {:ok, %{delivery: %{pickup_point_id: ^id}} = snapshot} = Snapshot.builder(cart)

      assert {:ok, %{items: 2, weight_grams: 700, subtotal: subtotal, postcode: "97214"}} =
               snapshot |> Request.of_snapshot(site_id(world)) |> Request.builder()

      assert subtotal == Amount.of("USD", 48)
    end
  end

  test "a visitor is told what the store shows, and nothing it does not", %{world: world} do
    world = rate(world, :post, :here, free_from: "80.00")
    id = site_id(world)

    assert %{
             takes: "3 to 5 days",
             today?: true,
             free_from: free,
             missing: missing
           } = Delivery.promise(%{site_id: id, subtotal: Amount.of("USD", 64)})

    assert {free, missing} == {Amount.of("USD", 80), Amount.of("USD", 16)}
    past = %{site_id: id, subtotal: Amount.of("USD", "100.00")}
    assert Money.zero?(Delivery.promise(past).missing)

    for switch <- [:show_takes, :same_day, :free_line],
        do: setting(world, Delivery.key(switch), false)

    assert %{takes: nil, today?: false, free_from: nil, missing: nil} =
             Delivery.promise(%{site_id: id, subtotal: Amount.of("USD", 64)})
  end

  test "whether a store can deliver at home, for its checks before it opens", %{world: world} do
    assert Delivery.ready(site_id(world)) == {:missing, :no_rate}
    world = rate(world, :post, :here)
    assert Delivery.ready(site_id(world)) == :ok
    MishkaCommerce.pause_shipping_zone!(thing(world, :here), as(world))
    assert Delivery.ready(site_id(world)) == {:missing, :zone_paused}
  end

  test "an answer is counted, without where it goes", %{world: world} do
    id = site_id(world)
    event = [:mishka_cms, :commerce_delivery, :offers]
    MishkaCommerce.Test.watch_telemetry([event], id)
    world |> rate(:post, :here) |> offers(country: "US", postcode: "97214")
    assert_received {:telemetry, ^event, %{count: 1, duration: _}, metadata}
    assert metadata == %{site_id: id, status: :offered}
  end
end
