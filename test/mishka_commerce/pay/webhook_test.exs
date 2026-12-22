# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.WebhookTest do
  use MishkaCommerce.Test.Case, async: true

  import Ecto.Query, only: [from: 2]
  import ExUnit.CaptureLog
  import MishkaCommerce.Test.Pay

  alias MishkaCommerce.Pay.Hooks.{EventProcess, WebhookReceived}
  alias MishkaCommerce.Pay.{InboxEvent, Tenant, WebhookRejection}
  alias MishkaCommerce.Repo

  @paid "payment_intent.succeeded"

  # A refused message leaves a line in the log.
  defp refused(world, id, opts) do
    {world, log} = with_log(fn -> message(world, @paid, id, opts) end)
    thing(world, :log, log)
  end

  defp rejections(world, provider \\ "stripe") do
    id = site_id(world)

    WebhookRejection
    |> Ash.read!(authorize?: false)
    |> Enum.filter(&(&1.site_id == id and &1.provider == provider))
  end

  describe "a message that is right" do
    test "is kept, worked by the job, and is a payment of that store" do
      world()
      |> store(:kiln)
      |> connected()
      |> bank(%{"pi_1" => %{"amount" => 4200, "currency" => "usd"}})
      |> message(@paid, "pi_1")
      |> assert_answered(200)
      |> tap(&assert [%{status: :pending, site_id: _id}] = events(&1))
      |> tap(&assert payments(&1) == [])
      |> worked()
      |> assert_paid("pi_1", 4200)
      |> tap(&assert [%{key_set: :test, status: :paid}] = payments(&1))
      |> tap(&assert [%{status: :processed}] = events(&1))
    end

    test "sent twice is one row and one payment, and so is one replayed later" do
      world =
        world()
        |> store(:kiln)
        |> connected()
        |> bank()
        |> message(@paid, "pi_1", event_id: "evt_same")
        |> message(@paid, "pi_1", event_id: "evt_same")
        |> assert_answered(200)
        |> worked()
        |> message(@paid, "pi_1", event_id: "evt_same")
        |> assert_answered(200)
        |> worked()
        |> assert_paid("pi_1", 1999)

      assert [%{event_id: "evt_same", status: :processed}] = events(world)
    end

    test "two at once are one row" do
      world = world() |> store(:kiln) |> connected() |> bank()

      answers =
        1..6
        |> Task.async_stream(fn _again ->
          post(world, @paid, "pi_1", event_id: "evt_same").status
        end)
        |> Enum.map(fn {:ok, status} -> status end)

      assert Enum.uniq(answers) == [200]
      assert [_one] = events(world)
    end

    test "worked at once by two jobs is one payment" do
      world = world() |> store(:kiln) |> connected() |> bank() |> message(@paid, "pi_1")
      [event] = events(world)

      1..4
      |> Task.async_stream(fn _again ->
        Ash.update(event, %{}, action: :process, authorize?: false)
      end)
      |> Stream.run()

      assert_paid(world, "pi_1", 1999)
    end

    test "an older read never writes over a newer one" do
      world =
        world()
        |> store(:kiln)
        |> connected()
        |> bank(%{"pi_1" => 1999})
        |> message(@paid, "pi_1")
        |> worked()

      [payment] = payments(world)
      later = DateTime.add(DateTime.utc_now(), 3600)

      Repo.update_all(
        from(p in "mishka_commerce_payments", where: p.provider_id == "pi_1"),
        set: [synced_at: later, status: "refunded"]
      )

      world |> message(@paid, "pi_1") |> worked()
      assert [%{status: :refunded, id: id}] = payments(world)
      assert id == payment.id
    end
  end

  describe "a message that is not" do
    test "forged, changed, late or unsigned is refused, counted, and kept nowhere" do
      world = world() |> store(:kiln) |> connected() |> bank()

      for {opts, reason} <- [
            {[secret: "whsec_forged"], "mismatch"},
            {[body: ~s({"id":"evt_1","type":"#{@paid}"})], "mismatch"},
            {[at: System.system_time(:second) - 3600], "too_old"}
          ] do
        world = world |> refused("pi_1", opts) |> assert_answered(400)
        assert events(world) == []
        assert Enum.any?(rejections(world), &(&1.reason == reason)), "no row says #{reason}"
        refute thing(world, :log) =~ key(world, :test, "webhook_secret")
      end

      refute_received {:asked, _method, _path, _key, _params}
    end

    test "larger than the limit is refused before it is read by anybody" do
      world = world() |> store(:kiln) |> connected() |> bank()
      large = String.duplicate("a", 1_000_001)
      name = Tenant.name(site_id(world), :test)

      assert %{status: 413} = post(world, @paid, "pi_1", body: large)

      kept =
        :post
        |> Plug.Test.conn("/webhooks/commerce/stripe/#{name}", "")
        |> Plug.Conn.put_private(:raw_body, large)
        |> MishkaCommerceWeb.WebhookController.receive(%{
          "provider" => "stripe",
          "tenant" => name
        })

      assert kept.status == 413
      assert events(world) == []

      assert Enum.any?(
               Ash.read!(WebhookRejection, authorize?: false),
               &(&1.reason == "too_large" and &1.tenant == nil)
             )
    end

    test "for a provider or a store nobody knows answers the same as a wrong signature" do
      world = world() |> store(:kiln) |> connected() |> bank()
      nobody = Tenant.name(Ecto.UUID.generate(), :test)

      for to <- [nobody, "shop:1:test", "commerce:x:test", "%"] do
        {conn, _log} = with_log(fn -> post(world, @paid, "pi_1", to: to) end)
        assert %{status: 400, resp_body: ""} = conn
      end
    end
  end

  describe "whose message" do
    test "one signed for a store is refused at another store's address" do
      world = world() |> store(:kiln) |> connected() |> store(:matcha) |> connected() |> bank()
      matcha = Tenant.name(site_id(world), :test)

      world
      |> store(:kiln)
      |> refused("pi_1", to: matcha)
      |> assert_answered(400)
      |> tap(&assert events(&1) == [])
      |> store(:matcha)
      |> tap(&assert events(&1) == [])
    end

    test "a test message is refused at the live address, and a live one at the test address" do
      world = world() |> store(:kiln) |> connected() |> bank()
      id = site_id(world)

      for {set, other} <- [test: :live, live: :test] do
        # With the other set's own secret too: the message says which mode it is of.
        for secret <- [key(world, set, "webhook_secret"), key(world, other, "webhook_secret")] do
          world
          |> refused("pi_1", set: set, to: Tenant.name(id, other), secret: secret)
          |> assert_answered(400)
        end
      end

      assert events(world) == []
    end

    test "a live message is a live payment, whatever mode the checkout is in now" do
      world =
        world()
        |> store(:kiln)
        |> connected()
        |> bank()
        |> message(@paid, "pi_9", set: :live)
        |> worked()

      assert [%{key_set: :live, provider_id: "pi_9"}] = payments(world)
      live = key(world, :live, "secret_key")
      assert_received {:asked, "GET", "/v1/payment_intents/pi_9", ^live, _params}
    end

    test "one name of a store written another way is not a second row" do
      world = world() |> store(:kiln) |> connected() |> bank()
      loud = "commerce:#{String.upcase(site_id(world))}:test"

      world
      |> message(@paid, "pi_1", event_id: "evt_same")
      |> message(@paid, "pi_1", event_id: "evt_same", to: loud)
      |> assert_answered(200)
      |> worked()
      |> assert_paid("pi_1", 1999)
      |> tap(&assert [%{tenant: "commerce:" <> _}] = events(&1))
    end

    test "another package's event is left alone, with telemetry that does not name it" do
      foreign = [:mishka_cms, :commerce_pay, :foreign_event]
      MishkaCommerce.Test.watch_telemetry([foreign])
      event = %MishkaPay.Event{provider: "stripe", id: "evt_1", type: "x", tenant: "other:1:live"}
      state = %{event: event, failed: nil}

      for hook <- [WebhookReceived, EventProcess] do
        assert hook.call(state) == {:reply, state}
        assert_received {:telemetry, ^foreign, %{count: 1}, %{provider: "stripe"} = said}
        refute inspect(said) =~ "other:1"
      end

      refute Enum.any?(Ash.read!(InboxEvent, authorize?: false), &(&1.event_id == "evt_1"))
    end
  end

  test "a message that cannot be worked now waits, with the reason, and is worked later" do
    down = fn world ->
      MishkaPay.Test.stub_http(&Plug.Conn.send_resp(&1, 500, "down"))
      world
    end

    world = world() |> store(:kiln) |> connected() |> down.() |> message(@paid, "pi_1")
    capture_log(fn -> worked(world) end)
    assert [%{status: :pending, last_error: "" <> _why}] = events(world)
    assert payments(world) == []

    world |> bank() |> worked() |> assert_paid("pi_1", 1999)
  end

  test "a provider that is off still tells what happened to its payments" do
    world()
    |> store(:kiln)
    |> connected()
    |> bank()
    |> tap(fn world ->
      MishkaCommerce.disconnect_provider!(connection(world),
        authorize?: false,
        tenant: site_id(world)
      )
    end)
    |> message(@paid, "pi_1")
    |> assert_answered(200)
    |> worked()
    |> assert_paid("pi_1", 1999)
  end

  test "who reads the messages: a store's own people theirs, a master all, and nobody writes" do
    world = world() |> store(:kiln) |> connected() |> bank() |> message(@paid, "pi_1")
    kiln = site_id(world)
    [event] = events(world)

    clerk = person(world, :clerk, ["admin:dashboard:commerce:payment"])

    assert [%{id: id}] =
             MishkaCommerce.latest_pay_events!(kiln, "stripe", actor: person(clerk))

    assert id == event.id
    assert Ash.read!(InboxEvent, actor: person(clerk)) == []
    assert {:error, _refused} = Ash.update(event, %{}, action: :process, actor: person(clerk))

    other = world |> store(:matcha) |> person(:owner)
    assert MishkaCommerce.latest_pay_events!(kiln, "stripe", actor: person(other)) == []

    packer = person(world, :packer)

    assert MishkaCommerce.latest_pay_events!(kiln, "stripe", actor: person(packer)) == []

    master = person(world, :master)
    assert event.id in Enum.map(Ash.read!(InboxEvent, actor: person(master)), & &1.id)

    assert {:error, _refused} =
             Ash.create(InboxEvent, %{provider: "stripe", event_id: "1", type: "x"},
               action: :receive,
               actor: person(master)
             )
  end

  test "a store's admin never reads what a listener said when a message failed" do
    world = world() |> store(:kiln) |> connected() |> bank() |> person(:owner)
    world = message(world, @paid, "pi_1")
    [event] = events(world)
    planted = "planted-#{System.unique_integer([:positive])}"
    Ash.update!(event, %{last_error: planted}, action: :note_error, authorize?: false)
    assert [%{last_error: ^planted}] = events(world)

    for query <- [[], [select: [:id, :last_error]]] do
      latest =
        MishkaCommerce.latest_pay_events!(site_id(world), "stripe",
          actor: person(world),
          query: query
        )

      assert [%{id: id}] = latest
      assert id == event.id
      refute inspect(latest, limit: :infinity) =~ planted
    end
  end
end
