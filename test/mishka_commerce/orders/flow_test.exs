# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.FlowTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Sales

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Orders.{Flow, FlowReport}

  defmodule Picked do
    @moduledoc false
    use MishkaCommerce.Plugin.FlowStep,
      key: "flow_test.picked",
      label: "Picked",
      summary: "Off the shelf.",
      after: "paid",
      who: "warehouse",
      target_hours: 4,
      reached_when: "the goods are off the shelf"

    @impl true
    def ready(%{total: total}, _site_id) do
      case Amount.plain(total) do
        "1.00" -> {:refuse, "The list is open."}
        "2.00" -> raise "broken"
        _more -> :ok
      end
    end
  end

  @wrapping %{name: "Gift wrapping", who: "packing", target_hours: 12, after: "paid"}

  setup do
    %{world: world() |> store(:kiln) |> person(:owner)}
  end

  defp adds(world, facts \\ %{}),
    do:
      act(
        world,
        "adds a step",
        &MishkaCommerce.add_flow_step(Map.merge(@wrapping, facts), as(&1)),
        keep: :step
      )

  defp does(world, what, fun), do: act(world, what, &fun.(thing(&1, :step), as(&1)))
  defp in_flow(world), do: for(step <- Flow.steps(site_id(world)), do: step.key)
  defp labels(world), do: for(step <- Flow.steps(site_id(world)), do: step.label)
  defp waiting(world, key), do: FlowReport.of(site_id(world)).waiting[key]

  test "a store has the five steps from the start, and orders reach them", %{world: world} do
    assert in_flow(world) == ~w(placed paid packed shipped delivered)
    assert waiting(sold(world, :mug), "paid") == 1
  end

  test "the orders of another store are not counted", %{world: world} do
    sold(world, :mug)
    other = world |> store(:matcha) |> person(:owner)
    assert %{waiting: waiting, arrived: 0} = FlowReport.of(site_id(other))
    assert waiting |> Map.values() |> Enum.sum() == 0
  end

  test "a step of the store's own stands after the step it names, and orders go through it", %{
    world: world
  } do
    world = world |> adds() |> assert_ok()
    assert labels(world) == ["Placed", "Paid", "Gift wrapping", "Packed", "Shipped", "Delivered"]

    %{key: key} = thing(world, :step)

    world
    |> sold(:mug)
    |> moves(:mug, "packed")
    |> assert_refused(~r/Gift wrapping/)
    |> moves(:mug, key)
    |> assert_at(:mug, key)
  end

  test "a deleted step an order stands on is not lost: the order goes on, and Undo brings it back",
       %{world: world} do
    world = adds(world)
    %{key: key} = thing(world, :step)

    world =
      world
      |> sold(:mug)
      |> moves(:mug, key)
      |> does("deletes it", &MishkaCommerce.remove_flow_step/2)
      |> assert_ok()

    refute key in in_flow(world)
    assert waiting(world, "paid") == 1

    world
    |> assert_at(:mug, key)
    |> moves(:mug, "packed")
    |> assert_ok()
    |> does("brings it back", &MishkaCommerce.restore_flow_step/2)
    |> assert_ok()

    assert Enum.at(in_flow(world), 2) == key
  end

  test "a step moves between Paid and the last one, nowhere else", %{world: world} do
    to = fn world, place ->
      does(world, "moves it to #{place}", &MishkaCommerce.move_flow_step(&1, place, &2))
    end

    world = world |> adds() |> to.(4) |> assert_ok()
    %{key: key} = thing(world, :step)
    assert in_flow(world) == ["placed", "paid", "packed", "shipped", key, "delivered"]
    world = world |> to.(2) |> assert_ok()
    assert in_flow(world) == ["placed", "paid", key, "packed", "shipped", "delivered"]

    world
    |> to.(1)
    |> assert_refused(~r/after Paid/)
    |> to.(5)
    |> assert_refused(~r/before the last/)
  end

  test "a core step is renamed and gets its first name back, and stays where it is", %{
    world: world
  } do
    world = thing(world, :step, step(world, "packed"))

    world =
      world
      |> does("renames it", &MishkaCommerce.update_flow_step(&1, %{name: "Boxed"}, &2))
      |> assert_ok()

    assert "Boxed" in labels(world)

    world
    |> does("takes the first name", &MishkaCommerce.use_first_step_name/2)
    |> assert_ok()
    |> does("deletes it", &MishkaCommerce.remove_flow_step/2)
    |> assert_refused(~r/not the store's own/)
    |> does("moves it", &MishkaCommerce.move_flow_step(&1, 3, &2))
    |> assert_refused()

    assert "Packed" in labels(world)
  end

  test "a step of the store's own keeps the name it was given, and always has one", %{
    world: world
  } do
    rename = fn world, facts ->
      does(world, "names it", &MishkaCommerce.update_flow_step(&1, facts, &2))
    end

    world = world |> adds() |> assert_ok()
    assert thing(world, :step).name == "Gift wrapping"

    world = world |> rename.(%{name: ""}) |> assert_refused(~r/required/)
    world = world |> rename.(%{name: "Wrapping"}) |> assert_ok()
    assert "Wrapping" in labels(world)

    world
    |> does("takes the first name", &MishkaCommerce.use_first_step_name/2)
    |> assert_refused(~r/only the name/)

    assert "Wrapping" in labels(world)
  end

  test "two steps have never one name, whatever its letters", %{world: world} do
    world
    |> adds(%{name: "pAcked"})
    |> assert_refused(~r/has this name/)
    |> adds(%{after: "placed"})
    |> assert_refused(~r/after Paid/)
    |> adds(%{after: "delivered"})
    |> assert_refused(~r/before the last/)
    |> adds(%{after: "nothing"})
    |> assert_refused(~r/not there/)
    |> adds(%{target_hours: 721})
    |> assert_refused()
    |> adds(%{name: String.duplicate("a", 25)})
    |> assert_refused()
  end

  test "a store has twenty steps of its own at most", %{world: world} do
    world = Enum.reduce(1..20, world, &(adds(&2, %{name: "Step #{&1}"}) |> assert_ok()))
    world |> adds(%{name: "One more"}) |> assert_refused(~r/at most 20/)
  end

  test "who may not extend the shop changes nothing", %{world: world} do
    world |> person(:packer) |> adds() |> assert_forbidden()
  end

  describe "the step of a plugin" do
    setup %{world: world}, do: %{world: plug_in(world, Picked)}

    test "joins after the step it names and leaves with its plugin", %{world: world} do
      assert in_flow(world) == [
               "placed",
               "paid",
               "flow_test.picked",
               "packed",
               "shipped",
               "delivered"
             ]

      picked = world |> site_id() |> Flow.steps() |> Enum.find(&(&1.kind == :plugin))
      assert picked.reached_when == "the goods are off the shelf"

      world = world |> sold(:mug) |> moves(:mug, "flow_test.picked") |> assert_ok()
      world = switch(world, "flow_test.picked", false)
      refute "flow_test.picked" in in_flow(world)
      world |> moves(:mug, "packed") |> assert_ok()
      assert "flow_test.picked" in in_flow(switch(world, "flow_test.picked", true))
    end

    test "is asked: a refusal keeps the order, and so does a failure", %{world: world} do
      world
      |> sold(:open, costs: "1.00")
      |> moves(:open, "flow_test.picked")
      |> assert_refused("The list is open.")
      |> sold(:broken, costs: "2.00")
      |> moves(:broken, "flow_test.picked")
      |> assert_refused(~r/did not say/)
      |> assert_at(:broken, "paid")
    end
  end

  test "the hourly job says how long a step really takes, without the test orders", %{
    world: world
  } do
    world = world |> sold(:mug) |> moves(:mug, "packed")

    for event <- history(world, :mug),
        event.step_key == "packed",
        do: Ash.Seed.update!(event, %{waited_seconds: 7200, age_seconds: 9000})

    packed = step(world, "packed")
    assert packed.took_seconds == nil

    assert %{took_seconds: 7200, age_seconds: 9000, took_count: 1} =
             Ash.update!(packed, %{}, action: :measure, tenant: site_id(world), authorize?: false)
  end
end
