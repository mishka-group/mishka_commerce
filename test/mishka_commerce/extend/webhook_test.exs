# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.WebhookTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue

  require Ash.Query

  alias AshOban.Test, as: Jobs
  alias MishkaCmsCore.Notify.Notification
  alias MishkaCommerce.{Events, PluginRun, TestHosts}
  alias MishkaCommerce.Extend.Changes.Reckon
  alias MishkaCommerce.Extend.{Outward, Sending, Webhook, WebhookDelivery}
  alias MishkaCommerce.Helpers.Secret

  defp shop,
    do: world() |> store(:plain) |> person(:keeper, ["admin:dashboard:commerce:developer"])

  defp hook(world, facts \\ %{}) do
    host = TestHosts.new()
    facts = Map.merge(%{secret_url: "https://#{host}/in", events: ["product.created"]}, facts)

    world
    |> thing(:host, host)
    |> act("adds a webhook", &MishkaCommerce.add_webhook(facts, as(&1)), keep: :hook)
  end

  defp answers(status) do
    test = self()

    Req.Test.stub(Sending, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      send(test, {:called, conn, body})

      conn
      |> Plug.Conn.put_resp_header("location", "https://elsewhere.example.com/")
      |> Plug.Conn.send_resp(status, "a secret answer")
    end)
  end

  defp calls(world) do
    [query: [sort: [inserted_at: :asc]]]
    |> Keyword.merge(as(world))
    |> MishkaCommerce.webhook_deliveries!()
  end

  defp run, do: Jobs.schedule_and_run_triggers({WebhookDelivery, :deliver}, actor: nil)

  defp made(world) do
    draft(world, :mug)
    listen(world)
  end

  defp now_due(world) do
    for %{state: :waiting} = call <- calls(world),
        do: Ash.Seed.update!(call, %{next_try_at: DateTime.utc_now()}, tenant: site_id(world))
  end

  defp header(conn, name), do: conn |> Plug.Conn.get_req_header(name) |> List.first()

  defp signature(conn) do
    ["t=" <> at | signed] = conn |> header("x-mishka-signature") |> String.split(",")
    %{at: String.to_integer(at), signed: for("v1=" <> hex <- signed, do: hex)}
  end

  defp fits?(%{at: at, signed: signed}, body, secret) do
    mac = :crypto.mac(:hmac, :sha256, secret, "#{at}.#{body}")
    Base.encode16(mac, case: :lower) in signed
  end

  defp plain(webhook), do: webhook.__metadata__.plaintext_secret

  test "what happened is sent signed, by a job, and the row says what was answered" do
    world = shop() |> hook() |> made()
    answers(200)
    assert [%{state: :waiting, event: "product.created", tries: 0} = call] = calls(world)
    refute_received {:called, _conn, _body}
    run()

    assert_received {:called, conn, body}
    secret = thing(world, :hook).__metadata__.plaintext_secret
    assert %{at: at, signed: [_one]} = signature = signature(conn)
    assert_in_delta at, DateTime.to_unix(DateTime.utc_now()), 5
    assert fits?(signature, body, secret)
    refute fits?(%{signature | at: at + 1}, body, secret)
    assert header(conn, "x-mishka-event") == "product.created"
    assert header(conn, "x-mishka-delivery") == call.id
    assert header(conn, "x-mishka-try") == "1 of 5"

    site_id = site_id(world)

    assert %{"id" => _id, "type" => "product.created", "store" => ^site_id, "test" => false} =
             told = Jason.decode!(body)

    assert %{"type" => "product", "id" => product, "attributes" => %{"status" => "draft"}} =
             told["data"]

    assert product == call.record_id
    assert [%{state: :sent, status_code: 200, tries: 1, next_try_at: nil} = sent] = calls(world)
    assert is_integer(sent.took_ms)
    refute inspect(Map.from_struct(sent), limit: :infinity) =~ "a secret answer"
    refute inspect(Map.from_struct(sent), limit: :infinity) =~ secret

    run()
    refute_received {:called, _conn, _body}
  end

  test "a call that fails is tried five times, later each time, and is given up" do
    world = shop() |> hook() |> made()
    answers(503)

    waits =
      for try <- 1..5 do
        now_due(world)
        run()
        assert_received {:called, conn, _body}
        assert header(conn, "x-mishka-try") == "#{try} of 5"
        [%{tries: ^try, status_code: 503} = call] = calls(world)

        {call.state,
         call.next_try_at && DateTime.diff(call.next_try_at, DateTime.utc_now(), :minute)}
      end

    assert [{:waiting, a}, {:waiting, b}, {:waiting, c}, {:waiting, d}, {:lost, nil}] = waits
    assert a < b and b < c and c < d
    assert a + b + c + d < 24 * 60
    now_due(world)
    run()
    refute_received {:called, _conn, _body}

    answers(200)
    [lost] = calls(world)
    world = act(world, "sends it again", &MishkaCommerce.send_webhook_again(lost, as(&1)))
    assert_ok(world)
    run()
    assert [%{state: :sent, tries: 1, failure: nil}] = calls(world)
  end

  test "a new secret is shown once, and for a day a call is signed with the old one too" do
    world = shop() |> hook() |> made()
    old = plain(thing(world, :hook))
    renewed = MishkaCommerce.renew_webhook_secret!(thing(world, :hook), as(world))
    new = plain(renewed)
    assert "whsec_" <> _random = new
    refute new == old
    answers(200)
    run()
    assert_received {:called, conn, body}
    assert %{signed: [_new, _old]} = both = signature(conn)
    assert fits?(both, body, new) and fits?(both, body, old)

    [row] = MishkaCommerce.webhooks!(as(world))
    refute Map.has_key?(row.__metadata__, :plaintext_secret)
    yesterday = DateTime.add(DateTime.utc_now(), -1, :minute)
    Ash.Seed.update!(row, %{old_secret_until: yesterday}, tenant: site_id(world))
    draft(world, :cup)
    listen(world)
    run()
    assert_received {:called, conn, body}
    assert %{signed: [_new]} = one = signature(conn)
    assert fits?(one, body, new)
    refute fits?(one, body, old)

    told = Ash.read!(MishkaCommerce.EventLog, tenant: site_id(world), authorize?: false)
    text = inspect(told, limit: :infinity, printable_limit: :infinity)
    refute text =~ new
    refute text =~ row.secret
  end

  test "a store has as many as its setting says, and a removed one does not count" do
    world = hook(shop())
    MishkaCmsCore.Settings.put("commerce.extend.webhooks", 1, site_id: site_id(world))
    assert_refused(hook(world), "This store may have 1 webhook.")
    MishkaCommerce.remove_webhook!(thing(world, :hook), as(world))
    assert_ok(hook(world))
  end

  test "a test and one more try have a pace, and what arrived is not sent once more" do
    world = shop() |> hook() |> made()
    answers(200)
    run()
    [sent] = calls(world)
    assert {:error, error} = MishkaCommerce.send_webhook_again(sent, as(world))
    assert Exception.message(error) =~ "It arrived already."

    id = thing(world, :hook).id
    for _press <- 1..10, do: assert({:ok, _call} = MishkaCommerce.test_webhook(id, as(world)))
    assert {:error, error} = MishkaCommerce.test_webhook(id, as(world))
    assert Exception.message(error) =~ "That was a lot at once."
    other = hook(shop())
    assert {:ok, _call} = MishkaCommerce.test_webhook(thing(other, :hook).id, as(other))
  end

  defp lost(world, lost),
    do:
      thing(world, :hook, fn world ->
        Ash.Seed.update!(hook_now(world), %{lost_in_a_row: lost}, tenant: site_id(world))
      end)

  defp lose(world) do
    [call | _older] = world |> calls() |> Enum.filter(&(&1.state == :waiting))
    Ash.Seed.update!(call, %{tries: 4}, tenant: site_id(world))
    run()
    world
  end

  defp hook_now(world), do: world |> as() |> MishkaCommerce.webhooks!() |> hd()

  test "an address that stopped answering turns its webhook off, and the keepers are told once" do
    world = shop() |> hook() |> lost(Reckon.most() - 1) |> made()
    site_id = site_id(world)
    host = thing(world, :host)
    answers(503)
    lose(world)
    assert %{on: false, off_why: :no_answer} = hook_now(world)

    assert [%{body: ^host, severity: :warn} = notice] = notices(world)
    refute inspect(notice) =~ "#{host}/in"

    world = draft(world, :cup)
    listen(world)
    assert [_the_first] = calls(world)

    on = MishkaCommerce.switch_webhook!(hook_now(world), true, as(world))
    assert %{on: true, off_why: nil, lost_in_a_row: 0, site_id: ^site_id} = on
  end

  test "one that arrives begins the count again, and a test never counts" do
    world = shop() |> hook() |> lost(Reckon.most() - 1) |> made()
    answers(200)
    run()
    assert %{on: true, lost_in_a_row: 0} = hook_now(world)

    world = lost(world, Reckon.most() - 1)
    MishkaCommerce.test_webhook!(thing(world, :hook).id, as(world))
    answers(503)
    lose(world)
    assert Enum.any?(calls(world), &match?(%{test: true, state: :lost}, &1))
    assert %{on: true, lost_in_a_row: 19} = hook_now(world)
  end

  defp notices(world) do
    keeper = person(world)

    Notification
    |> Ash.Query.filter(user_id == ^keeper.id)
    |> Ash.read!(authorize?: false, tenant: site_id(world), page: false)
  end

  test "one that is not due is not sent" do
    shop() |> hook() |> made()
    answers(500)
    run()
    assert_received {:called, _conn, _body}
    run()
    refute_received {:called, _conn, _body}
  end

  test "an address into the own network is refused, as it is saved and however it is written" do
    world = shop()

    for url <- [
          "https://127.0.0.1/in",
          "https://10.1.2.3/in",
          "https://169.254.169.254/latest/meta-data",
          "https://[::1]/in",
          "https://[::ffff:127.0.0.1]/in",
          "https://0x7f000001/in",
          "http://hooks.example.com/in",
          "https://user:pass@hooks.example.com/in",
          "ftp://hooks.example.com/in",
          "nonsense"
        ],
        do: assert_refused(hook(world, %{secret_url: url}))

    host = TestHosts.new()
    TestHosts.leads(host, {192, 168, 1, 10})
    assert_refused(hook(world, %{secret_url: "https://#{host}/in"}))
    assert MishkaCommerce.webhooks!(as(world)) == []
  end

  test "a name that points into the own network later reaches nothing" do
    world = shop() |> hook() |> made()
    answers(200)
    TestHosts.leads(thing(world, :host), {10, 0, 0, 5})
    run()
    refute_received {:called, _conn, _body}
    assert [%{state: :waiting, failure: :address, status_code: nil}] = calls(world)
  end

  test "a redirect is not followed: it is a call that failed" do
    world = shop() |> hook() |> made()
    answers(302)
    run()
    assert_received {:called, _conn, _body}
    refute_received {:called, _conn, _body}
    assert [%{state: :waiting, failure: :redirect, status_code: 302}] = calls(world)
  end

  test "an address nobody answers at is tried again" do
    world = shop() |> hook() |> made()
    Req.Test.stub(Sending, &Req.Test.transport_error(&1, :econnrefused))
    run()
    assert [%{state: :waiting, failure: :no_way}] = calls(world)
    now_due(world)
    Req.Test.stub(Sending, &Req.Test.transport_error(&1, :timeout))
    run()
    assert [%{state: :waiting, failure: :no_answer, tries: 2}] = calls(world)
  end

  test "one that is off is sent nothing, and nothing of meanwhile later" do
    world = shop() |> hook() |> made()
    answers(200)
    MishkaCommerce.switch_webhook!(thing(world, :hook), false, as(world))
    assert [%{state: :lost, failure: :off}] = calls(world)
    draft(world, :cup)
    listen(world)
    assert [_the_first] = calls(world)
    MishkaCommerce.switch_webhook!(thing(world, :hook), true, as(world))
    run()
    refute_received {:called, _conn, _body}
  end

  test "a removed one leaves its deliveries, frees its address and forgets its secret" do
    world = shop() |> hook() |> made()
    MishkaCommerce.remove_webhook!(thing(world, :hook), as(world))
    assert MishkaCommerce.webhooks!(as(world)) == []
    assert [call] = calls(world)
    assert %{webhook: %{removed_at: %DateTime{}}} = Ash.load!(call, :webhook, as(world))
    assert {:error, _gone} = MishkaCommerce.send_webhook_again(call, as(world))

    row =
      Ash.get!(Webhook, thing(world, :hook).id,
        action: :master_get,
        authorize?: false,
        tenant: nil,
        actor: person(person(world, :master))
      )

    assert row.secret == nil
    assert_ok(hook(world, %{secret_url: thing(world, :hook).secret_url}))
  end

  test "its secret is shown once and kept sealed, and no log of the store has it or the address" do
    world = hook(shop())
    secret = thing(world, :hook).__metadata__.plaintext_secret
    assert "whsec_" <> _random = secret
    [row] = MishkaCommerce.webhooks!(as(world))
    assert row.secret != secret
    assert Secret.open(row.secret, Secret.place(row, :secret)) == {:ok, secret}
    refute inspect(row, limit: :infinity) =~ row.secret

    told = Ash.read!(MishkaCommerce.EventLog, tenant: site_id(world), authorize?: false)
    text = inspect(told, limit: :infinity, printable_limit: :infinity)
    refute text =~ secret
    refute text =~ thing(world, :host)
    assert_in_words(Webhook)
  end

  test "an address is there once, with at least one event that is told" do
    world = hook(shop())
    url = thing(world, :hook).secret_url
    assert_refused(hook(world, %{secret_url: url}), "This address is on the list already.")
    assert_refused(hook(world, %{events: []}), "Pick at least one event.")
    assert_refused(hook(world, %{events: ["cart.left"]}))

    assert_refused(
      hook(world, %{secret_url: "https://#{TestHosts.new()}/" <> String.duplicate("a", 200)})
    )
  end

  test "a test is a made-up record that says so" do
    world = hook(shop(), %{events: ["order.paid", "product.created"]})
    answers(204)
    id = thing(world, :hook).id
    assert_ok(act(world, "sends a test", &MishkaCommerce.test_webhook(id, as(&1))))
    run()
    assert_received {:called, _conn, body}

    assert %{"test" => true, "type" => "order.paid", "data" => %{"attributes" => about}} =
             Jason.decode!(body)

    assert about["number"] == "TEST-1001"
    assert [%{state: :sent, test: true, status_code: 204}] = calls(world)
    assert %{sent: 0} = Ash.load!(thing(world, :hook), :sent, as(world))

    MishkaCommerce.switch_webhook!(thing(world, :hook), false, as(world))
    assert_refused(act(world, "sends a test", &MishkaCommerce.test_webhook(id, as(&1))))
  end

  test "another store hears nothing of it, and who may not sees nothing" do
    world = shop() |> hook() |> made()
    other = world |> store(:other) |> person(:owner)
    draft(other, :cup)
    listen(other)
    assert MishkaCommerce.webhooks!(as(other)) == []
    assert calls(other) == []
    id = thing(world, :hook).id
    assert_refused(act(other, "sends a test", &MishkaCommerce.test_webhook(id, as(&1))))

    packer = world |> store(:plain) |> person(:packer)
    assert MishkaCommerce.webhooks!(as(packer)) == []
    assert MishkaCommerce.webhook_deliveries!(as(packer)) == []
    assert_forbidden(act(packer, "sends a test", &MishkaCommerce.test_webhook(id, as(&1))))
    assert [_one] = calls(person(world, :keeper))
  end

  test "each event told outward comes from a notice of Commerce, with the record it is about" do
    for notice <- Outward.notices(), do: assert(notice in Events.notices())

    order = %{id: "a", number: "1", step: "customs", state: :open}
    moved = %{order: order, step: "customs", from: "paid", reached: [:packed, :shipped]}

    assert [%{event: "order.step_changed"}, %{event: "order.shipped"} = shipped] =
             Outward.of(Events.order_step_done(), moved)

    assert %{record_id: "a", called: "1"} = shipped
    assert shipped.facts == %{"step" => "customs", "from" => "paid", "state" => "open"}

    assert Outward.of(Events.stock_moved(), %{move: %{variant_id: "v", quantity: -2}}) == [
             %{event: "stock.changed", record_id: "v", called: nil, facts: %{"quantity" => -2}}
           ]

    assert Outward.heard_as(Events.store_opened()) == []
    for event <- Outward.all(), do: assert(Outward.label(event) != "")
  end

  test "an order is told with its facts and nobody's name or address" do
    facts = MishkaCommerce.Extend.Body.sample("order.paid", Ecto.UUID.generate())

    refute Enum.any?(
             ~w(email name address phone ship_to bill_to),
             &(&1 in Enum.map(Map.keys(facts.data.attributes), fn key -> to_string(key) end))
           )

    assert Jason.encode!(facts)
  end

  test "after 30 days a call is gone" do
    world = shop() |> hook() |> made()
    [call] = calls(world)

    Ash.Seed.update!(call, %{inserted_at: DateTime.add(DateTime.utc_now(), -31, :day)},
      tenant: site_id(world)
    )

    Jobs.schedule_and_run_triggers({WebhookDelivery, :prune}, actor: nil)
    assert calls(world) == []
  end

  test "a notice told without a webhook costs one question and opens nothing" do
    world = shop()
    PluginRun.tell(Events.product_deleted(), %{product_id: "x", name: "x"}, site_id(world))
    listen(world)
    assert calls(world) == []
  end
end
