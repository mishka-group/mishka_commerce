# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.RulesTest do
  @moduledoc "Rules (#57): when something happens, if it is so, do that, once, in a job, and never in a circle."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers, only: [customer: 2, customer: 3]
  import MishkaCommerce.Test.Catalogue, only: [draft: 2, live: 2, live: 3]
  import MishkaCommerce.Test.Sales

  alias MishkaCmsCore.Notify.Notification
  alias MishkaCmsCore.Test.Text
  alias MishkaCommerce.Custom.{RuleRun, Rules}
  alias MishkaCommerce.Events
  alias MishkaCommerce.Extend.Happening

  @over_100 %{
    "field" => "total",
    "op" => "over",
    "value" => %{"amount" => "100.00", "currency" => "USD"}
  }
  @hold %{"field" => "hold"}
  @settings ["admin:dashboard:commerce:settings"]
  @orders ["admin:dashboard:commerce:order"]
  @tell %{"field" => "tell"}

  defp shop, do: world() |> store(:tea) |> person(:owner)

  defp rule(world, name, facts) do
    facts =
      Map.merge(%{name: "Rule #{name}", event: "order.paid", steps: [@hold]}, Map.new(facts))

    thing(world, name, MishkaCommerce.add_rule!(facts, as(world)))
  end

  defp works(world) do
    AshOban.Test.schedule_and_run_triggers({RuleRun, :perform})
    world
  end

  defp heard(world, notice, payload),
    do: tap(world, &(:ok = Happening.note(notice, payload, site_id(&1)))) |> listen()

  defp paid(world, name) do
    order = now(world, name)
    heard(world, Events.order_paid(), %{order: order})
  end

  defp runs(world, name),
    do: Enum.filter(MishkaCommerce.rule_runs!(as(world)), &(&1.rule_id == thing(world, name).id))

  defp states(world, name), do: world |> runs(name) |> Enum.map(& &1.state)

  test "a paid order over the amount is held, with the name of the rule as the reason, and a small one is not" do
    world =
      shop()
      |> rule(:large, conditions: [@over_100], steps: [@hold, @tell])
      |> sold(:big, costs: "200.00")
      |> sold(:small, costs: "9.00")
      |> paid(:big)
      |> paid(:small)

    assert now(world, :big).state != :on_hold
    world = works(world)

    assert %{state: :on_hold, hold_reason: "Rule: " <> reason} = now(world, :big)
    assert reason =~ "Rule large"
    assert now(world, :small).state == :open
    assert Enum.sort(states(world, :large)) == [:done, :skipped]

    assert %{outcomes: [:done, :done], called: called} =
             Enum.find(runs(world, :large), &(&1.state == :done))

    assert called == now(world, :big).number
    assert %{ran: 1, failed: 0} = Ash.load!(thing(world, :large), [:ran, :failed], as(world))
  end

  test "it hears a notice after its transaction, by the way every notice goes" do
    world = shop() |> rule(:placed, event: "order.placed", steps: [@tell])

    world =
      act(world, "an order is placed", fn world ->
        order = world |> sold(:one) |> thing(:one)
        {:ok, order}
      end)

    assert_told(world, Events.order_placed())
    world = listen(world)
    assert states(world, :placed) == [:waiting]
  end

  test "a run says what it took as a telemetry event, with no word of the order" do
    ran = [:mishka_cms, :commerce_custom, :rule_ran]
    ref = :telemetry_test.attach_event_handlers(self(), [ran])
    on_exit(fn -> :telemetry.detach(ref) end)
    world = shop() |> rule(:hold, steps: [@hold]) |> sold(:one) |> paid(:one) |> works()
    here = site_id(world)
    id = thing(world, :hold).id

    assert_received {^ran, ^ref, %{steps: 1, waited_ms: waited}, %{site_id: ^here} = about}
    assert waited >= 0
    assert about == %{site_id: here, rule_id: id, event: "order.paid", state: :done}
  end

  test "an order is put first in the list to pack, and a line is printed on its slip once" do
    card = %{"field" => "slip", "value" => "Add the thank-you card"}
    first = %{"field" => "pack_first"}

    world =
      shop()
      |> rule(:first, steps: [first, card])
      |> rule(:same, steps: [first, card])
      |> sold(:one)
      |> paid(:one)
      |> works()

    assert %{pack_first: true, slip_lines: ["Add the thank-you card"]} = now(world, :one)
    outcomes = for name <- [:first, :same], %{outcomes: did} <- runs(world, name), do: did
    assert Enum.sort(outcomes) == [[:done, :done], [:nothing, :nothing]]
  end

  test "a parcel nobody hears of any more is told of, by the number of its order" do
    world = shop() |> rule(:slow, event: "shipment.slow", steps: [@tell]) |> sold(:one)
    %{id: id, number: number} = now(world, :one)
    slow = %{shipment: %{id: Ash.UUID.generate(), order_id: id, order_number: number, part: 1}}
    world = world |> heard(Events.shipment_quiet(), slow) |> works()
    assert [%{state: :done, called: ^number}] = runs(world, :slow)
  end

  test "one event is one run, however often it is heard" do
    world =
      shop() |> rule(:once, steps: [@tell]) |> sold(:one) |> paid(:one) |> paid(:one) |> works()

    world = world |> paid(:one) |> works()
    assert states(world, :once) == [:done]
  end

  test "what a rule does starts no other rule" do
    world =
      shop()
      |> rule(:hold, steps: [@hold])
      |> rule(:changed, event: "order.cancelled", steps: [@tell])
      |> sold(:one)
      |> paid(:one)
      |> hear(Events.order_changed())

    world = act(world, "the job runs", fn world -> works(world) && :ok end)
    assert now(world, :one).state == :on_hold

    assert_told(world, Events.order_changed(), fn payload ->
      assert payload.by_rule == hd(runs(world, :hold)).id
    end)

    heard(world, Events.order_paid(), %{order: now(world, :one), by_rule: Ash.UUID.generate()})

    assert [_the_first] = runs(world, :hold)
  end

  test "a rule that something keeps answering is stopped" do
    world = shop() |> live(:mug) |> rule(:busy, event: "product.updated", steps: [@tell])
    payload = %{product: thing(world, :mug)}

    for _change <- 1..11, do: heard(world, Events.product_updated(), payload)
    works(world)

    assert %{done: 10, failed: 1} = Enum.frequencies(states(world, :busy))
    assert Enum.find(runs(world, :busy), &(&1.state == :failed)).error =~ "10"
  end

  test "a switch turns it off, also for a run that waits, and a deleted one is back with Undo" do
    world = shop() |> rule(:off, []) |> sold(:one) |> paid(:one)
    off = MishkaCommerce.turn_rule!(thing(world, :off), false, as(world))
    works(world)

    assert [%{state: :skipped, why: :switched_off}] = runs(world, :off)
    assert now(world, :one).state == :open

    world |> sold(:two) |> paid(:two)
    assert length(runs(world, :off)) == 1

    off = MishkaCommerce.archive_rule!(off, as(world))
    assert MishkaCommerce.list_rules!(as(world)) == []
    MishkaCommerce.restore_rule!(off, as(world))
    assert [%{on: false}] = MishkaCommerce.list_rules!(as(world))
  end

  test "a step that fails is told, and tried again from there" do
    world =
      shop()
      |> rule(:two, steps: [%{"field" => "note", "value" => "Look here"}, @hold])
      |> sold(:one)
      |> answer(Events.order_before_change(), fn _payload -> {:refuse, "Not today."} end)
      |> paid(:one)
      |> works()

    assert [%{state: :failed, error: "Not today.", outcomes: [:done]} = run] = runs(world, :two)

    number = thing(world, :one).number

    assert [%{body: body} | _others] =
             Ash.read!(Notification, authorize?: false, tenant: site_id(world))
             |> Enum.filter(&(&1.type == "commerce:rule:failed"))

    assert Text.unmarked(body) ==
             "\"#{thing(world, :two).name}\", for #{number}: Not today."

    world = answer(world, Events.order_before_change(), fn payload -> {:ok, payload} end)
    MishkaCommerce.try_rule_again!(run, as(world))
    works(world)

    assert [%{state: :done, outcomes: [:done, :done], error: nil}] = runs(world, :two)
    assert Enum.count(history(world, :one), &(&1.kind == :note)) == 1
    assert now(world, :one).state == :on_hold
  end

  test "a run has the parts as they were when it heard" do
    world = shop() |> rule(:hold, steps: [@hold]) |> sold(:one) |> paid(:one)
    MishkaCommerce.update_rule!(thing(world, :hold), %{steps: [@tell]}, as(world))
    works(world)
    assert now(world, :one).state == :on_hold
  end

  test "each condition is asked of the order and its buyer" do
    world =
      shop()
      |> live(:mug, tags: ["Fragile"])
      |> customer(:mara, tags: ["Studio"])
      |> customer(:dana)

    mug = thing(world, :mug)

    line = %{
      reference: "one",
      name: "Mug",
      product_id: mug.id,
      quantity: 1,
      unit: "50.00",
      total: "50.00"
    }

    world =
      world
      |> sold(:first,
        customer_id: thing(world, :mara).id,
        lines: [line],
        ship_to: %{country: "DE"}
      )
      |> sold(:second, customer_id: thing(world, :mara).id)
      |> sold(:danas, customer_id: thing(world, :dana).id)

    fits = fn conditions ->
      {:ok, %{some: some}} =
        Rules.try_out(%{event: "order.placed", conditions: conditions}, as(world))

      ids = Enum.map(some, & &1.id)
      Enum.filter([:first, :second, :danas], &(thing(world, &1).id in ids))
    end

    ask = fn field, op, value -> %{"field" => field, "op" => op, "value" => value} end

    assert fits.([]) == [:first, :second, :danas]
    assert fits.([ask.("tagged", "has", "fragile")]) == [:first]
    assert fits.([ask.("country", "is", "DE")]) == [:first]
    assert fits.([ask.("country", "not", "DE")]) == [:second, :danas]
    assert fits.([%{"field" => "first_order"}]) == [:first, :danas]
    assert fits.([ask.("buyer_tag", "has", "studio")]) == [:first, :second]
    assert fits.([ask.("buyer_tag", "not", "studio")]) == [:danas]
    assert fits.([ask.("buyer_orders", "over", 1)]) == [:first, :second]
    assert fits.([ask.("buyer_orders", "under", 2)]) == [:danas]
    assert fits.([ask.("on_the_road", "over", 0)]) == []
    assert fits.([ask.("way", "is", "offline:cash_on_delivery")]) == []
    assert fits.([ask.("country", "not", "DE"), ask.("buyer_tag", "has", "studio")]) == [:second]
    assert fits.([ask.("nothing", "is", "known")]) == []
  end

  test "trying a rule counts, says what another amount would do, and changes nothing" do
    world =
      shop()
      |> sold(:a, costs: "60.00")
      |> sold(:b, costs: "120.00")
      |> sold(:c, costs: "250.00")
      |> sold(:unpaid, costs: "900.00", paid: false)

    asked = %{event: "order.paid", conditions: [@over_100]}

    assert_changes(world, %{}, fn world ->
      assert {:ok, %{looked: 3, fits: 2, some: [_c, _b], half: 3, double: 1}} =
               Rules.try_out(asked, as(world))

      world
    end)
  end

  test "a variant that runs low is told to the team by its name" do
    world =
      shop()
      |> live(:mug)
      |> rule(:low, event: "stock.low", steps: [@tell], conditions: [])

    [variant | _more] = MishkaCommerce.Test.Catalogue.variants(world, :mug)
    payload = %{product_id: thing(world, :mug).id, variant_id: variant.id, state: :low}
    world |> heard(Events.stock_ran_low(), payload) |> works()

    assert [%{title: "Rule low"} | _others] =
             Ash.read!(Notification, authorize?: false, tenant: site_id(world))
             |> Enum.filter(&(&1.type == "commerce:rule:told"))

    assert [%{state: :done, called: "" <> _name}] = runs(world, :low)
  end

  describe "what a rule may be" do
    test "a name once, no part twice, and only parts its event has" do
      world = shop() |> rule(:large, conditions: [@over_100])
      same = %{name: "RULE LARGE", event: "order.paid", steps: [@hold]}

      world
      |> act("the same name", &MishkaCommerce.add_rule(same, as(&1)))
      |> assert_refused(~r/name of a rule/)
      |> act(
        "a condition twice",
        &MishkaCommerce.add_rule(
          %{name: "b", conditions: [@over_100, @over_100], steps: [@hold]},
          as(&1)
        )
      )
      |> assert_refused(~r/same condition twice/)
      |> act(
        "a step twice",
        &MishkaCommerce.add_rule(%{name: "b", steps: [@hold, @hold]}, as(&1))
      )
      |> assert_refused(~r/same step twice/)
      |> act("no step", &MishkaCommerce.add_rule(%{name: "b", steps: []}, as(&1)))
      |> assert_refused(~r/one step/)
      |> act(
        "a step of an order for a product",
        &MishkaCommerce.add_rule(%{name: "b", event: "product.created", steps: [@hold]}, as(&1))
      )
      |> assert_refused(~r/step that needs/)
      |> act(
        "an amount of another currency",
        &MishkaCommerce.add_rule(
          %{
            name: "b",
            conditions: [put_in(@over_100, ["value", "currency"], "EUR")],
            steps: [@hold]
          },
          as(&1)
        )
      )
      |> assert_refused(~r/condition that needs/)
    end

    test "another person of the store needs the permission of the settings" do
      shop()
      |> person(:packer, @orders ++ ["admin:dashboard:commerce:order_move"])
      |> act("makes a rule", &MishkaCommerce.add_rule(%{name: "x", steps: [@hold]}, as(&1)))
      |> assert_forbidden()
    end

    test "another store hears nothing" do
      world = shop() |> rule(:large, []) |> store(:other) |> person(:owner) |> sold(:theirs)
      paid(world, :theirs)
      works(world)
      assert MishkaCommerce.rule_runs!(as(world)) == []
      assert now(world, :theirs).state == :open
    end
  end

  describe "what a rule looks at" do
    test "is tried out and made by who may see and do what it does" do
      world = shop() |> customer(:mara) |> sold(:one)
      tell = [%{"field" => "tell"}]
      over = [%{"field" => "buyer_orders", "op" => "over", "value" => 0}]
      hold = [%{"field" => "hold"}]

      for {holds, conditions, steps, may?} <- [
            {[], [], tell, false},
            {@orders, [], tell, true},
            {@orders, over, tell, false},
            {@orders, [], hold, false},
            {@orders ++ ["admin:dashboard:commerce:customer"], over, tell, true},
            {@orders ++ ["admin:dashboard:commerce:order_move"], [], hold, true}
          ] do
        name = "Rule #{System.unique_integer([:positive])}"

        world =
          person(
            world,
            String.to_atom("p#{System.unique_integer([:positive])}"),
            @settings ++ holds
          )

        rule = %{name: name, event: "order.placed", conditions: conditions, steps: steps}

        assert match?({:ok, _tried}, Rules.try_out(rule, as(world))) == (may? or steps == hold)
        world = act(world, "makes it", &MishkaCommerce.add_rule(rule, as(&1)))
        if may?, do: assert_ok(world), else: assert_refused(world, ~r/permission/)
      end
    end

    test "names the record of a run to who may read it" do
      world = shop() |> sold(:one)
      keeper = world |> person(:keeper, @settings) |> as()
      rule = %{name: "Tell", event: "order.placed", steps: [%{"field" => "tell"}]}
      MishkaCommerce.add_rule!(rule, as(world))
      order = now(world, :one)
      heard(world, Events.order_placed(), %{order: order})

      assert [%{called: called, record_id: %Ash.ForbiddenField{}}] =
               MishkaCommerce.rule_runs!(keeper)

      assert %Ash.ForbiddenField{} = called
      assert [%{record_id: id}] = MishkaCommerce.rule_runs!(as(world))
      assert id == order.id
    end

    test "is no way round the permission of the customers" do
      world = person(shop(), :clerk, @settings ++ @orders)
      conditions = [%{"field" => "buyer_tag", "op" => "has", "value" => "nine"}]
      rule = %{event: "order.placed", conditions: conditions, steps: [@tell]}
      assert {:error, sentence} = Rules.try_out(rule, as(world))
      assert sentence =~ "customers"
    end
  end

  test "every part is said in words" do
    world = shop() |> draft(:mug)
    site_id = site_id(world)

    for event <- MishkaCommerce.Custom.Moments.all() do
      assert MishkaCommerce.Custom.Moments.label(event) != ""
      fields = MishkaCommerce.Custom.RuleParts.asked(event, site_id)
      labels = Enum.map(fields, & &1.label)
      assert labels == Enum.uniq(labels)
      assert MishkaCommerce.Custom.RuleParts.done(event, site_id) != []
    end
  end
end
