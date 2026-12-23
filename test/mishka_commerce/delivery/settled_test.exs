# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.SettledTest do
  @moduledoc "Which price a buyer has agreed to, and what the order keeps of it."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCmsCore.Test.Text, only: [unmarked: 1]
  import MishkaCommerce.Test.Delivery

  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Delivery.{Answer, Rates, Request, ShippingRate, Told}
  alias MishkaCommerce.Test

  @offer %{
    "service" => "air",
    "name" => "By air",
    "takes" => "1 day",
    "price_minor" => 1_900,
    "currency" => "USD",
    "ref" => "quote_81",
    "valid_until" => "2030-01-01T10:00:00Z"
  }

  setup do
    %{world: world() |> store(:kiln) |> person(:owner) |> zone(:here, ["US"])}
  end

  defp choose(world, facts, key, seen, opts \\ []),
    do: world |> facts(facts) |> Delivery.choose(key, [seen_minor: seen] ++ opts)

  defp key(world, name), do: "rate:" <> thing(world, name).id

  defp cart(delivery, ship_to) do
    line = %{reference: "one", name: "Mug", quantity: 1, unit_minor: 4_800, total_minor: 4_800}

    Map.merge(delivery, %{
      currency: "USD",
      ship_to: ship_to,
      lines: [line],
      items_minor: 4_800,
      total_minor: 4_800 + delivery.delivery_minor
    })
  end

  describe "a guess is not a price" do
    test "nobody said where it goes", %{world: world} do
      world = world |> rate(:post, :here) |> near() |> pickup(:studio)

      for key <- [key(world, :post), "local"] do
        assert {:refuse, sentence} = choose(world, [], key, 600)
        assert unmarked(sentence) == "Say where your order goes first."
      end

      pickup = "pickup:" <> thing(world, :studio).id
      assert {:ok, %{kind: :pickup, estimate: false}} = choose(world, [], pickup, 0)
    end

    test "local delivery waits for the postcode", %{world: world} do
      world = near(world)
      assert {:refuse, "Write your postcode" <> _} = choose(world, [country: "US"], "local", 500)

      at = [country: "US", postcode: "97214"]
      assert {:ok, %{price_minor: 500}} = choose(world, at, "local", 500)

      away = [country: "US", postcode: "10001"]
      assert {:refuse, "Your address is outside" <> _} = choose(world, away, "local", 500)
    end

    test "and the snapshot of a cart takes none of them", %{world: world} do
      world = world |> rate(:post, :here) |> near()
      ship_to = %{country: "US", postcode: "97214", line1: "1 Alder Street"}

      %{offers: [guessed, _local]} = offers(world)
      %{offers: [settled, waits]} = offers(world, country: "US")

      assert %{delivery: %{estimate: true}} = guess = Answer.to_snapshot(guessed)
      assert %{delivery: %{depends_on: "postcode"}} = waiting = Answer.to_snapshot(waits)

      assert {:error, _not_settled} = guess |> cart(ship_to) |> Snapshot.builder()
      assert {:error, _not_settled} = waiting |> cart(ship_to) |> Snapshot.builder()

      assert {:ok, %Snapshot{}} =
               settled |> Answer.to_snapshot() |> cart(ship_to) |> Snapshot.builder()
    end
  end

  describe "a price that is another one now" do
    test "is told with both, whether it rose or fell", %{world: world} do
      world = rate(world, :post, :here, price_minor: 700)

      for {seen, before} <- [{600, "$6.00"}, {900, "$9.00"}] do
        assert {:changed, %{offer: %{price_minor: 700}, seen_minor: ^seen, sentence: sentence}} =
                 choose(world, [country: "US"], key(world, :post), seen)

        assert unmarked(sentence) == "Post costs $7.00 now. It was #{before} when you picked it."
      end
    end

    test "a courier that raised its price between the two", %{world: world} do
      world = courier(world, fn _request -> {:ok, [@offer]} end)
      assert %{offers: [%{key: key, price_minor: 1_900}]} = offers(world, country: "US")

      world = courier(world, fn _request -> {:ok, [%{@offer | "price_minor" => 2_100}]} end)

      assert {:changed, %{offer: %{price_minor: 2_100}, seen_minor: 1_900}} =
               choose(world, [country: "US"], key, 1_900)
    end

    test "a courier that is slow at that moment is asked again, and its offer is not gone", %{
      world: world
    } do
      world = courier(world, fn _request -> Process.sleep(:infinity) end)

      assert {:again, sentence} =
               choose(world, [country: "US"], "carrier:test.any_courier:air", 1_900, limit: 100)

      assert unmarked(sentence) =~ "Any courier did not answer in time."
    end
  end

  describe "what the order keeps" do
    defp free_delivery(minor) do
      part = %{discount_id: "one", name: "Free", kind: "free_delivery", delivery_minor: minor}

      %{
        currency: "USD",
        items_minor: 4_800,
        delivery_off_minor: minor,
        total_minor: 4_800,
        plain: nil,
        parts: [part]
      }
    end

    test "of a rate: its days, its zone and what it cost before a discount", %{world: world} do
      world = rate(world, :post, :here)
      zone = thing(world, :here).id
      assert {:ok, offer} = choose(world, [country: "US"], key(world, :post), 600)

      assert %{
               delivery_minor: 0,
               delivery: %{
                 kind: "rate",
                 name: "Post",
                 takes: "3 to 5 days",
                 price_minor: 600,
                 zone_id: ^zone,
                 zone_name: "Here"
               }
             } = free = Answer.to_snapshot(offer, off_minor: 600)

      free = cart(free, %{country: "US"})
      assert {:error, [%{field: :discounts}]} = Snapshot.builder(free)

      assert {:ok, snapshot} =
               free |> Map.put(:discounts, free_delivery(600)) |> Snapshot.builder()

      assert Snapshot.of(%{snapshot: Snapshot.dump(snapshot)}) == snapshot
    end

    test "of a courier: its name, its reference and till when it holds the price", %{world: world} do
      world = courier(world, fn _request -> {:ok, [@offer]} end)
      key = "carrier:test.any_courier:air"
      assert {:ok, offer} = choose(world, [country: "US"], key, 1_900)
      assert %{delivery: kept} = Answer.to_snapshot(offer)

      assert %{
               kind: "carrier",
               carrier: "Any courier",
               ref: "quote_81",
               valid_until: "2030-01-01T10:00:00Z",
               needs_label: true
             } = kept
    end

    test "of a pickup: where it was, whatever becomes of the place", %{world: world} do
      world = pickup(world, :studio)
      id = thing(world, :studio).id
      assert {:ok, offer} = choose(world, [country: "US"], "pickup:" <> id, 0)

      assert %{delivery: %{pickup_point_id: ^id, needs_label: false, pickup: place}} =
               Answer.to_snapshot(offer)

      assert place == %{
               name: "Studio",
               address: "1420 SE Alder Street",
               hours: "Every day, 10:00 to 18:00"
             }
    end
  end

  describe "a product with no weight" do
    @mug %{quantity: 1, unit_minor: 2_000, weight_grams: 900}
    @bowl %{quantity: 20, unit_minor: 100}

    test "keeps a rate by weight away, says why, and touches no flat one", %{world: world} do
      world =
        world
        |> rate(:post, :here, per_kg_minor: 200)
        |> rate(:flat, :here, price_minor: 900)

      answer = offers(world, country: "US", lines: [@mug, @bowl])
      assert prices(answer) == [{"Flat", 900}]
      assert %{unweighed: 20, left_out: [%{name: "Post", why: :no_weight}]} = answer

      weighed = offers(world, country: "US", lines: [@mug, Map.put(@bowl, :weight_grams, 100)])
      assert %{unweighed: 0, left_out: []} = weighed
      assert prices(weighed) == [{"Post", 1_000}, {"Flat", 900}]
    end

    test "costs nothing to send where the cart is large enough for a free delivery", %{
      world: world
    } do
      world = rate(world, :post, :here, per_kg_minor: 200, free_from_minor: 4_000)
      assert prices(offers(world, country: "US", lines: [@mug, @mug, @bowl])) == [{"Post", 0}]
    end

    test "is no question for a courier", %{world: world} do
      test = self()

      world =
        courier(world, fn request ->
          send(test, {:asked, request.weight_grams})
          {:ok, [@offer]}
        end)

      assert %{left_out: [%{why: :no_weight}]} =
               offers(world, country: "US", lines: [@mug, @bowl])

      refute_received {:asked, _weight}
      assert %{offers: [_air]} = offers(world, country: "US", lines: [@mug])
      assert_received {:asked, 900}
    end

    test "a file has none and needs none", %{world: world} do
      world = rate(world, :post, :here, per_kg_minor: 200)
      file = %{quantity: 1, unit_minor: 500, delivered: false}

      assert %{unweighed: 0, offers: [%{price_minor: 600}]} =
               offers(world, country: "US", lines: [@mug, file])
    end
  end

  describe "a request" do
    test "has the sums of its lines from the one way it is made", %{world: world} do
      lines = [%{quantity: 2, unit_minor: 2_400, weight_grams: 350}]
      {:ok, request} = Request.builder(%{site_id: site_id(world), country: "US", lines: lines})
      assert %{items: 2, subtotal_minor: 4_800, weight_grams: 700, unweighed: 0} = request

      world = rate(world, :post, :here)
      assert {:ok, %{status: :offered}} = Rates.offers(request)
      assert [{"Post", 600}] = prices(offers(world, country: "US", lines: lines))
    end

    test "refuses a discount above its line, and a country that is none", %{world: world} do
      line = %{quantity: 1, unit_minor: 100, discount_minor: 500}
      facts = %{site_id: site_id(world), lines: [line]}
      assert {:error, _over} = Request.builder(facts)
      assert {:error, _none} = Request.builder(%{site_id: site_id(world), country: "ZZ"})
    end
  end

  describe "a courier" do
    test "is not asked for a guess", %{world: world} do
      test = self()
      world = world |> rate(:post, :here) |> courier(fn _request -> send(test, :asked) end)

      assert %{offers: [%{name: "Post"}], left_out: [%{why: :needs_address}]} = offers(world)
      refute_received :asked
    end

    test "is given the whole address, the box and who sends it", %{world: world} do
      test = self()

      world =
        world
        |> box(:small, 100)
        |> courier(fn request ->
          send(test, {:asked, request})
          {:ok, []}
        end)

      offers(world,
        country: "US",
        city: "Portland",
        line1: "1 Alder Street",
        postcode: "97214"
      )

      assert_received {:asked, request}

      assert %{
               estimate: false,
               way: :out,
               city: "Portland",
               line1: "1 Alder Street",
               weight_grams: 600,
               box: %{length_mm: 200, width_mm: 150, height_mm: 100},
               ship_from: %{country: "US"},
               parcels: []
             } = request
    end

    test "that is wrong says in which part", %{world: world} do
      for {answer, part} <- [
            {Map.delete(@offer, "currency"), "currency"},
            {%{@offer | "currency" => "EUR"}, "currency"},
            {%{@offer | "price_minor" => 19.5}, "price_minor"},
            {%{@offer | "valid_until" => "soon"}, "valid_until"}
          ] do
        world = courier(world, fn _request -> {:ok, [answer]} end)

        assert %{left_out: [%{why: :wrong_answer, detail: ^part}]} =
                 offers(world, country: "US")
      end
    end

    test "that needs more of the address says so", %{world: world} do
      world = courier(world, fn _request -> {:needs, :postcode} end)
      assert %{left_out: [%{why: :needs_address}]} = offers(world, country: "US")

      assert {:refuse, "Write your whole address first" <> _} =
               choose(world, [country: "US"], "carrier:test.any_courier:air", 1_900)
    end

    test "may be a locker: a place, and no label", %{world: world} do
      locker =
        Map.merge(@offer, %{
          "needs_label" => false,
          "place" => %{"name" => "Locker 12", "address" => "Main Square"}
        })

      world = courier(world, fn _request -> {:ok, [locker]} end)
      key = "carrier:test.any_courier:air"
      assert {:ok, offer} = choose(world, [country: "US"], key, 1_900)

      assert %{delivery: %{needs_label: false, pickup: %{name: "Locker 12"}}} =
               Answer.to_snapshot(offer)
    end

    test "is never called while a transaction is open", %{world: world} do
      world = rate(world, :post, :here)
      repo = AshPostgres.DataLayer.Info.repo(ShippingRate, :mutate)

      assert {:ok, %{status: :offered}} =
               repo.transaction(fn -> offers(world, country: "US") end)

      world = courier(world, fn _request -> {:ok, [@offer]} end)

      assert_raise ArgumentError, ~r/before the transaction opens/, fn ->
        repo.transaction(fn -> offers(world, country: "US") end)
      end
    end
  end

  describe "near the shop" do
    test "a part of a postcode is not the beginning of another", %{world: world} do
      world = world |> zone(:isles, ["GB"]) |> near(postcodes: ["E1", "972"])

      for {code, offered?} <- [
            {"E1 6AN", true},
            {"e16an", true},
            {"E10 5AB", false},
            {"E17 4PP", false},
            {"E1W 1AA", false},
            {"97214-1234", true}
          ] do
        %{offers: offers} = offers(world, country: "US", postcode: code)
        assert {code, offers != []} == {code, offered?}
      end
    end

    test "by a distance that a plugin measured", %{world: world} do
      world = near(world, by: :distance, distance: 5)
      at = [country: "US", postcode: "97214"]
      assert %{offers: [], left_out: [%{why: :not_measured}]} = offers(world, at)

      for {said, key} <- [{{:ok, 4.9}, :offers}, {{:ok, 5.1}, :left_out}, {:unknown, :left_out}] do
        world = measured(world, fn %{postcode: "97214"} -> said end)
        assert [%{key: "local"}] = world |> offers(at) |> Map.fetch!(key)
      end

      assert %{offers: [%{depends_on: :distance}]} = offers(world, country: "US")
    end
  end

  describe "what each product page is told" do
    test "is read once, and again after the seller changed something", %{world: world} do
      world = rate(world, :post, :here, free_from_minor: 8_000)
      :sys.get_state(Told)
      asked = %{site_id: site_id(world), subtotal_minor: 6_400}
      assert %{takes: "3 to 5 days", missing_minor: 1_600} = Delivery.promise(asked)

      assert {%{takes: "3 to 5 days"}, 0} = Test.queries(fn -> Delivery.promise(asked) end)

      MishkaCommerce.update_shipping_rate!(thing(world, :post), %{takes: "1 day"}, as(world))
      :sys.get_state(Told)
      assert %{takes: "1 day"} = Delivery.promise(asked)
    end
  end
end
