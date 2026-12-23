# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.PayTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Pay
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaCommerce.{Money, Pay}
  alias MishkaCommerce.Pay.Way
  alias MishkaCommerce.Plugin.PayWay
  alias MishkaCommerceWeb.Components

  @paid "payment_intent.succeeded"

  defp usd(minor), do: Money.new(minor, "USD") |> elem(1)

  defp asked(more) do
    asked =
      Map.merge(
        %{
          way: "stripe:card",
          cart_id: Ecto.UUID.generate(),
          cart_version: "v1",
          attempt: 1,
          total: usd(5000),
          tax: nil,
          lines: [%{name: "Mug", quantity: 2, unit: usd(2500)}],
          success_url: "https://shop.test/thanks",
          cancel_url: "https://shop.test/checkout",
          email: "buyer@example.com"
        },
        more
      )

    Map.put_new(asked, :snapshot, bought(max(asked.total.minor, 0)))
  end

  defp order(checkout, id) do
    %{
      id: id,
      cart_id: checkout.cart_id,
      cart_version: checkout.cart_version,
      total: Pay.Checkout.total(checkout)
    }
  end

  # With no tax service, so that these sales have no tax to say.
  defp checkout(world, more \\ %{}) do
    world |> switch("provider_tax", false) |> site_id() |> Pay.checkout(asked(more))
  end

  defp keys_of(world), do: Enum.map(Pay.ways(site_id(world)), & &1.key)

  defp ways(world), do: MishkaCommerce.pay_ways!(as(world))
  defp way(world, key), do: Enum.find(ways(world), &(Pay.WayInfo.key(&1) == key))

  defp off(world) do
    MishkaCommerce.disconnect_provider!(connection(world),
      tenant: site_id(world),
      authorize?: false
    )

    world
  end

  defp by_hand?, do: match?({:ok, _here}, MishkaPay.Provider.fetch("offline"))

  describe "a checkout" do
    test "uses the test keys in test mode, and the answer says so" do
      cart = Ecto.UUID.generate()

      world =
        world()
        |> store(:kiln)
        |> connected()
        |> bank()
        |> act("pays", &checkout(&1, %{cart_id: cart, attempt: 3}))
        |> assert_ok()

      assert {:ok, %{url: "https://" <> _, checkout: %{id: id} = kept}} = world.last
      assert %{key_set: :test, provider: "stripe", by_hand: false, state: :open} = kept

      key = key(world, :test, "secret_key")
      assert_received {:asked, "POST", "/v1/checkout/sessions", ^key, params}
      assert params["client_reference_id"] == id
      assert params["metadata[key_set]"] == "test"
      assert params["line_items[0][price_data][unit_amount]"] == "2500"
      assert params["line_items[0][quantity]"] == "2"
    end

    test "uses the live keys once the store is live, never the other set" do
      world = world() |> store(:kiln) |> connected("stripe", mode: :live) |> bank()
      assert {:ok, %{checkout: %{key_set: :live}}} = checkout(world)
      live = key(world, :live, "secret_key")
      assert_received {:asked, "POST", "/v1/checkout/sessions", ^live, _params}
      refute_received {:asked, _method, _path, _other_key, _params}
    end

    test "asks for the total and for nothing else, when the lines say another" do
      world = world() |> store(:kiln) |> connected() |> bank()

      for lines <- [[%{name: "Mug", quantity: 2, unit: usd(2000)}], [], nil] do
        assert {:ok, _opened} = checkout(world, %{lines: lines, total: usd(4321)})
        assert_received {:asked, "POST", _path, _key, params}
        assert params["line_items[0][price_data][unit_amount]"] == "4321"
        assert params["line_items[0][quantity]"] == "1"
        refute params["line_items[1][quantity]"]
      end
    end

    test "is refused for a way that is off, of a provider that is off, or of another store" do
      world = world() |> store(:kiln) |> connected() |> bank() |> person(:owner)
      gone = "This way to pay is not offered now. Pick another one."

      world
      |> act("pays with nothing", &checkout(&1, %{way: "stripe:gold"}))
      |> assert_refused(gone)

      world
      |> act("pays another sum than was bought", &checkout(&1, %{snapshot: bought(4999)}))
      |> assert_refused("The total of this cart has to be worked out again.")

      world |> act("pays less than nothing", &checkout(&1, %{total: usd(-1)})) |> assert_refused()

      MishkaCommerce.withhold_pay_way!(way(world, "stripe:card"), as(world))
      world |> act("pays", &checkout/1) |> assert_refused(gone)
      MishkaCommerce.offer_pay_way!(way(world, "stripe:card"), as(world))

      world |> off() |> act("pays", &checkout/1) |> assert_refused(gone)
      world |> store(:matcha) |> act("pays", &checkout/1) |> assert_refused(gone)
      refute_received {:asked, _method, _path, _key, _params}
    end

    test "is refused when its way was turned off between the page and the press" do
      world = world() |> store(:kiln) |> connected() |> connected("paypal") |> bank()
      gone = "This way to pay is not offered now. Pick another one."
      assert keys_of(world) == ["stripe:card", "paypal"]

      # A provider with its plugin off has no way left, not even its own page.
      world = world |> switch("card", false) |> switch("paypal", false)
      assert keys_of(world) == []

      for way <- ["stripe:card", "paypal", "stripe"] do
        world |> act("pays", &checkout(&1, %{way: way})) |> assert_refused(gone)
      end

      sale = %{total: usd(5000), delivery: nil}
      refute MishkaCommerce.Plugin.PayWay.fits?("paypal", nil, sale, site_id(world))
      refute MishkaCommerce.Plugin.PayWay.fits?("stripe", "card", sale, site_id(world))
      refute_received {:asked, _method, _path, _key, _params}
    end

    test "a provider connected while its plugin is off gets no way of its own" do
      world = world() |> store(:kiln) |> switch("paypal", false) |> connected("paypal")
      assert ways(world) == []
      assert keys_of(world) == []
    end

    test "asked twice is one checkout, and other terms need another attempt" do
      world = world() |> store(:kiln) |> connected() |> person(:owner)
      MishkaCommerce.Test.Provider.start()
      same = %{cart_id: Ecto.UUID.generate()}

      assert {:ok, %{checkout: %{id: id}}} = checkout(world, same)
      assert {:ok, %{checkout: %{id: ^id}}} = checkout(world, same)
      changed = "This checkout has changed. Go back to your cart and try again."

      world
      |> act("pays less", &checkout(&1, Map.put(same, :total, usd(1))))
      |> assert_refused(changed)
      |> tap(&MishkaCommerce.set_provider_mode!(connection(&1), :live, as(&1)))
      |> act("pays with the other keys", &checkout(&1, same))
      |> assert_refused(changed)

      assert {:ok, %{checkout: %{key_set: :live}}} = checkout(world, Map.put(same, :attempt, 2))
    end

    test "says a plain sentence when the provider is down, and nothing of what it said" do
      world = world() |> store(:kiln) |> connected()

      MishkaCommerce.Test.watch_telemetry(
        [[:mishka_cms, :commerce_pay, :checkout, :stop]],
        site_id(world)
      )

      MishkaPay.Test.stub_http(fn conn ->
        conn
        |> Plug.Conn.put_status(401)
        |> Req.Test.json(%{"error" => %{"message" => "Invalid API Key: sk_test_abc"}})
      end)

      assert {:error, sentence} = checkout(world)
      refute sentence =~ "sk_test"
      assert_received {:telemetry, _event, _times, %{outcome: outcome, key_set: :test}}
      refute outcome == :ok
    end

    test "holds the money on the card when the store takes it as the order ships" do
      world =
        world()
        |> store(:kiln)
        |> connected()
        |> setting("commerce.pay.capture_when_sent", true)
        |> bank()

      assert {:ok, _opened} = checkout(world)
      assert_received {:asked, "POST", _path, _key, params}
      assert params["payment_intent_data[capture_method]"] == "manual"
    end
  end

  describe "a payment" do
    test "cannot be written into another store by naming it" do
      world = world() |> store(:kiln) |> connected() |> store(:matcha) |> bank()
      kiln = world |> store(:kiln) |> site_id()
      args = %{provider: "stripe", payment_id: "pi_1", tenant: Pay.Tenant.name(kiln, :test)}

      assert {:error, error} =
               Ash.create(Pay.Payment, args,
                 action: :sync,
                 tenant: site_id(world),
                 authorize?: false
               )

      assert Exception.message(error) =~ "another store"
      refute_received {:asked, _method, _path, _key, _params}
    end

    test "is written by no person, and read by whoever may see payments" do
      world =
        world() |> store(:kiln) |> connected() |> bank() |> message(@paid, "pi_1") |> worked()

      owner = person(world, :owner)
      assert [payment] = MishkaCommerce.payments!(as(owner))
      args = %{provider: "stripe", payment_id: "pi_2", tenant: payment.tenant}

      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.create(Pay.Payment, args, [action: :sync] ++ as(owner))

      packer = person(world, :packer)
      assert MishkaCommerce.payments!(as(packer)) == []
    end
  end

  describe "money given back" do
    test "uses the keys it was paid with, after the store changed mode and left the provider" do
      world =
        world()
        |> store(:kiln)
        |> connected("stripe", mode: :live)
        |> bank()

      {:ok, %{checkout: %{id: id}}} = checkout(world)
      said = %{"amount" => 5000, "metadata" => %{"mishka_pay_reference" => id}}
      world |> bank(%{"pi_1" => said}) |> message(@paid, "pi_1", set: :live) |> worked()

      scope = [tenant: site_id(world), authorize?: false]
      MishkaCommerce.set_provider_mode!(connection(world), :test, scope)
      off(world)

      [payment] = payments(world)
      live = key(world, :live, "secret_key")

      assert {:ok, %{status: :succeeded}} = Pay.refund(payment, usd(2000), reference: "refund-1")
      assert_received {:asked, "POST", "/v1/refunds", ^live, params}
      assert params["amount"] == "2000"
      assert params["metadata[mishka_pay_reference]"] == "refund-1"

      # A second one is a refund of its own: the keys say many.
      assert {:ok, _second} = Pay.refund(payment, usd(1000), reference: "refund-2")
    end
  end

  describe "the ways to pay" do
    test "come with the provider, in an order the store changes" do
      world = world() |> store(:kiln) |> connected() |> connected("paypal") |> person(:owner)
      assert keys_of(world) == ["stripe:card", "paypal"]

      world
      |> act(
        "moves the first up",
        &MishkaCommerce.move_pay_way_up(way(&1, "stripe:card"), as(&1))
      )
      |> assert_refused("It is the first way to pay already.")
      |> act("moves the last down", &MishkaCommerce.move_pay_way_down(way(&1, "paypal"), as(&1)))
      |> assert_refused("It is the last way to pay already.")
      |> act("moves PayPal up", &MishkaCommerce.move_pay_way_up(way(&1, "paypal"), as(&1)))
      |> assert_ok()
      |> assert_announced("payments", :changed)

      assert keys_of(world) == ["paypal", "stripe:card"]
    end

    test "a way moved by two people at once still leaves one order" do
      world = world() |> store(:kiln) |> connected() |> person(:owner)
      scope = [tenant: site_id(world), authorize?: false]

      for {provider, place} <- [{"b", 1}, {"c", 2}, {"d", 3}] do
        Ash.create!(Way, %{provider: provider, position: place}, [action: :system_keep] ++ scope)
      end

      last = List.last(ways(world))

      1..3
      |> Task.async_stream(fn _again -> MishkaCommerce.move_pay_way_up(last, scope) end)
      |> Enum.each(fn {:ok, answer} -> assert {:ok, _moved} = answer end)

      assert Enum.map(ways(world), & &1.position) == [0, 1, 2, 3]
      assert hd(ways(world)).provider == "d"
    end

    test "are offered only while their provider takes payments" do
      world = world() |> store(:kiln) |> connected() |> person(:owner)
      MishkaCommerce.withhold_pay_way!(way(world, "stripe:card"), as(world))
      off(world)

      world
      |> act("offers it", &MishkaCommerce.offer_pay_way(way(&1, "stripe:card"), as(&1)))
      |> assert_refused("Stripe is not connected. Connect it first.")
    end

    test "give their provider its look: its first way's, and a card when nobody described it" do
      defmodule Marked do
        use MishkaCommerce.Plugin.PayWay,
          key: "test_marked",
          label: "Marked",
          summary: "With a mark of its own.",
          provider: "test_marked",
          tone: :warn,
          image: "/images/bank.svg"
      end

      world() |> store(:kiln) |> plug_in(Marked)

      assert PayWay.look("test_marked") == %{icon: "card", tone: :warn, image: "/images/bank.svg"}
      assert PayWay.look("nobody") == %{icon: "card", tone: :info, image: nil}
      assert PayWay.look("stripe") != PayWay.look("paypal")

      tile = render_component(&Components.tile/1, PayWay.look("test_marked"))
      assert tile =~ ~s(src="/images/bank.svg")
    end

    test "a plugin's way that cannot pay a sale is left out, and one that fails too" do
      defmodule Limited do
        use MishkaCommerce.Plugin.PayWay,
          key: "test_limited",
          label: "Limited",
          summary: "Up to ten dollars.",
          provider: "stripe",
          method: "limited"

        @impl true
        def fits?(%{total: %{minor: 13}}, _site_id), do: raise("broken")
        def fits?(%{total: %{minor: minor}}, _site_id), do: minor <= 1000
      end

      world = world() |> store(:kiln) |> plug_in(Limited) |> connected()
      sale = &%{total: usd(&1), delivery: nil}
      id = site_id(world)
      assert "stripe:limited" in Enum.map(Pay.ways(id, sale.(1000)), & &1.key)
      refute "stripe:limited" in Enum.map(Pay.ways(id, sale.(1001)), & &1.key)

      ExUnit.CaptureLog.capture_log(fn ->
        refute "stripe:limited" in Enum.map(Pay.ways(id, sale.(13)), & &1.key)
      end)
    end
  end

  describe "a payment settled by hand" do
    test "is opened, marked paid by a person of the store, and given back, with no provider" do
      if by_hand?() do
        world =
          world()
          |> store(:kiln)
          |> connected("offline", mode: :live)
          |> person(:owner)

        assert keys_of(world) == [
                 "offline:cash_on_delivery",
                 "offline:bank_transfer",
                 "offline:pay_at_pickup"
               ]

        assert {:ok, %{checkout: %{by_hand: true, key_set: :live} = asked}} =
                 checkout(world, %{way: "offline:bank_transfer"})

        worked(world)
        assert [%{status: :pending, way: "bank_transfer"} = waits] = payments(world)

        order = Ecto.UUID.generate()
        assert {:waiting, %{state: :waiting}} = Pay.settle(asked, waits, order(asked, order))
        refute Pay.paid_in_full?(asked)

        packer = person(world, :packer)
        by = person(world).id

        assert {:error, %Ash.Error.Forbidden{}} =
                 Ash.update(waits, %{}, [action: :mark_paid] ++ as(packer))

        assert {:ok, %{status: :paid}} = Ash.update(waits, %{}, [action: :mark_paid] ++ as(world))
        worked(world)
        assert [payment] = payments(world)

        assert {:ok, %{state: :settled, order_id: ^order}} =
                 Pay.settle(asked, payment, order(asked, order))

        assert Pay.paid_in_full?(asked)

        assert {:ok, _given} = Pay.refund(payment, usd(500), reference: "r-1", by: by)
        worked(world)
        assert [%{status: :partially_refunded} = payment] = payments(world)
        assert Pay.refunded(payment).minor == 500
        refute Pay.paid_in_full?(asked)
      end
    end

    test "has no test mode, and another store does not take it" do
      if by_hand?() do
        world = world() |> store(:kiln) |> person(:owner)

        world
        |> act("connects it in test mode", fn world ->
          MishkaCommerce.connect_provider(%{provider: "offline", mode: :test}, as(world))
        end)
        |> assert_refused("This provider has no test mode.")
        |> connected("offline", mode: :live)
        |> store(:matcha)
        |> act("pays by hand", &checkout(&1, %{way: "offline:bank_transfer"}))
        |> assert_refused()
      end
    end
  end
end
