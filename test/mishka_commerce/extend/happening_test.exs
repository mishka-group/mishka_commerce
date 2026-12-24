# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.HappeningTest do
  # Not async: one test puts listeners of its own in the place of Commerce's.
  use MishkaCommerce.Test.Case, async: false

  import ExUnit.CaptureLog
  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Sales

  alias AshOban.Test, as: Jobs
  alias MishkaCommerce.Custom.Rules
  alias MishkaCommerce.Events
  alias MishkaCommerce.Extend.{Body, Happening, Telling, WebhookDelivery}
  alias MishkaCommerce.{Repo, TestHosts}
  alias MishkaCommerce.Test.Stock

  defmodule Deaf do
    @behaviour Happening

    @impl true
    def waits?(event, _site_id), do: event == "product.created"

    @impl true
    def happened(_happening), do: raise("cannot hear")
  end

  @system [authorize?: false]

  defp shop(kind \\ :plain), do: world() |> store(kind) |> person(:owner)

  defp hook(world, events) do
    facts = %{secret_url: "https://#{TestHosts.new()}/in", events: events}
    act(world, "adds a webhook", &MishkaCommerce.add_webhook(facts, as(&1)), keep: :hook)
  end

  defp waiting(world), do: MishkaCommerce.happenings!([tenant: site_id(world)] ++ @system)

  defp calls(world),
    do: MishkaCommerce.webhook_deliveries!([tenant: site_id(world)] ++ @system)

  defp told(world), do: world |> listen() |> calls() |> Enum.map(& &1.event) |> Enum.sort()

  defp hand, do: Oban.drain_queue(queue: :commerce_told)

  test "what happened stands in the database with it, whoever tells the plugins, and is gone once it was handed over" do
    world = shop() |> hook(["product.created"]) |> draft(:mug)
    id = thing(world, :mug).id
    assert [%{event: "product.created", record_id: ^id, state: :waiting} = noted] = waiting(world)
    assert calls(world) == []

    hand()
    assert waiting(world) == []
    assert [%{happening_id: happening, happened_at: at, record_id: ^id} = call] = calls(world)
    assert {happening, at} == {noted.id, noted.inserted_at}
    assert %{created: created, moment: %{"status" => "draft"}} = Body.of(call)
    assert created == DateTime.to_iso8601(at)
  end

  test "what is rolled back was never to be told" do
    world = hook(shop(), ["product.created"])

    assert {:error, :no} =
             Repo.transaction(fn ->
               draft(world, :mug)
               assert [_noted] = waiting(world)
               Repo.rollback(:no)
             end)

    assert waiting(world) == []
    assert told(world) == []
  end

  test "nothing is written when nobody waits: no webhook, one for something else, or one that is off" do
    world = shop() |> draft(:mug) |> hook(["order.paid"]) |> draft(:cup)
    assert waiting(world) == []

    world = hook(world, ["product.created"])
    MishkaCommerce.switch_webhook!(thing(world, :hook), false, as(world))
    assert waiting(draft(world, :pot)) == []
  end

  test "handed over twice, a webhook has one call" do
    world = shop() |> hook(["product.created"]) |> draft(:mug)
    [happening] = waiting(world)
    assert Telling.happened(happening) == :ok
    assert Telling.happened(happening) == :ok
    assert [_one] = calls(world)
  end

  test "a rule stands at the same door: one run however often it is handed over, and none for what a rule did" do
    rule = %{name: "Tell", event: "product.updated", steps: [%{"field" => "tell"}]}

    world =
      shop()
      |> draft(:mug)
      |> hook(["product.updated"])
      |> act("adds a rule", &MishkaCommerce.add_rule(rule, as(&1)))

    changed = %{product: thing(world, :mug)}
    :ok = Happening.note(Events.product_updated(), changed, site_id(world))
    [happening] = waiting(world)
    assert Rules.happened(happening) == :ok
    assert Rules.happened(happening) == :ok
    assert [%{event: "product.updated"}] = MishkaCommerce.rule_runs!(as(world))

    by_rule = Map.put(changed, :by_rule, Ash.UUID.generate())
    :ok = Happening.note(Events.product_updated(), by_rule, site_id(world))
    hand()
    assert waiting(world) == []
    assert [_the_first] = MishkaCommerce.rule_runs!(as(world))
    assert [_the_change, _of_the_rule] = calls(world)
  end

  test "a notice that does not name its record is told to nobody outside, and breaks nothing" do
    world = hook(shop(), ["order.paid", "order.cancelled", "product.updated", "stock.changed"])
    id = Ash.UUID.generate()

    for {notice, payload} <- [
          {Events.order_paid(), %{}},
          {Events.order_paid(), %{order: %{number: "KC-1"}}},
          {Events.order_changed(), %{order: %{id: id}}},
          {Events.product_updated(), %{product: nil}},
          {Events.stock_moved(), %{move: %{quantity: 1}}}
        ],
        do: assert(:ok == Happening.note(notice, payload, site_id(world)))

    assert waiting(world) == []
    :ok = Happening.note(Events.order_paid(), %{order: %{id: id}}, site_id(world))
    assert [%{event: "order.paid", record_id: ^id, called: nil}] = waiting(world)
  end

  test "one listener that fails keeps the others from nothing, and is asked again until it is lost" do
    Application.put_env(:mishka_commerce, :listeners, [Deaf, Telling])
    on_exit(fn -> Application.delete_env(:mishka_commerce, :listeners) end)
    world = shop() |> hook(["product.created"]) |> draft(:mug)

    log = capture_log(fn -> hand() end)
    assert log =~ "Deaf.happened"
    assert [%{state: :waiting}] = waiting(world)
    assert [_one] = calls(world)

    log =
      capture_log(fn ->
        world
        |> waiting()
        |> hd()
        |> Ash.Changeset.for_update(:system_lose, %{}, [tenant: site_id(world)] ++ @system)
        |> Ash.update!()
      end)

    assert log =~ "product.created could not be told"
    assert [%{state: :lost} = lost] = waiting(world)
    hand()
    assert [_still_one] = calls(world)

    Ash.Seed.update!(lost, %{inserted_at: DateTime.add(DateTime.utc_now(), -31, :day)},
      tenant: site_id(world)
    )

    Jobs.schedule_and_run_triggers({Happening, :prune}, actor: nil)
    assert waiting(world) == []
  end

  test "an order that is cancelled is told so, once" do
    world = :kiln |> shop() |> hook(["order.cancelled"]) |> sold(:mug, paid: false)
    MishkaCommerce.hold_order!(thing(world, :mug), "Asked to wait", as(world))
    assert told(world) == []

    MishkaCommerce.cancel_order!(
      now(world, thing(world, :mug)),
      %{end_reason: "Asked to"},
      as(world)
    )

    assert told(world) == ["order.cancelled"]
    assert [%{facts: %{"state" => "ended"}, called: "" <> _number}] = calls(world)
  end

  test "an order a courier brings from Paid to Delivered was shipped too" do
    events = ["order.step_changed", "order.shipped", "order.delivered"]
    world = :kiln |> shop() |> hook(events) |> sold(:mug)
    before = world |> told() |> Enum.count(&(&1 == "order.step_changed"))

    world
    |> thing(:mug)
    |> Ash.Changeset.for_update(
      :system_reach,
      %{to: "delivered"},
      [tenant: site_id(world)] ++ @system
    )
    |> Ash.update!()

    assert told(world) ==
             ["order.delivered", "order.shipped"] ++
               List.duplicate("order.step_changed", before + 1)

    assert %{moment: %{"step" => "delivered", "from" => "paid"}} =
             world |> calls() |> Enum.find(&(&1.event == "order.shipped")) |> Body.of()
  end

  test "the stock of a variant is told as numbers, and every record of every event can be sent" do
    world = shop() |> hook(["stock.changed"]) |> live(:mug) |> Stock.stocked(:mug, 7) |> listen()
    assert [%{record_id: "" <> _id} = call | _more] = calls(world)
    assert %{data: %{attributes: about}, moment: moment} = body = Body.of(call)
    assert %{on_hand: 7, available: 7} = about
    assert %{"after" => 7} = moment
    assert Jason.encode!(body)
  end

  test "what a body cannot say in JSON is left out, and the call is still sent" do
    world = shop() |> hook(["product.created"]) |> draft(:mug)

    assert %{data: %{attributes: nil}} =
             body =
             Body.of(%WebhookDelivery{
               id: Ash.UUID.generate(),
               event: "stock.changed",
               site_id: site_id(world),
               record_id: Ash.UUID.generate(),
               inserted_at: DateTime.utc_now(),
               facts: %{}
             })

    assert Jason.encode!(body)
  end
end
