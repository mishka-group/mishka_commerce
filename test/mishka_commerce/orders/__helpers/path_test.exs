# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Helpers.PathTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Orders.Helpers.Path

  @steps for {key, on?} <- [
               {"placed", true},
               {"paid", true},
               {"own_gift", false},
               {"packed", true},
               {"shipped", true},
               {"delivered", true}
             ],
             do: %{key: key, label: String.capitalize(key), on?: on?}

  defp order(at, more \\ %{}) do
    Map.merge(%{step_key: at, state: :open, payment_state: :paid, delivery: nil}, more)
  end

  defp goes(how, order, to), do: Path.plan(how, @steps, order, to)

  test "a person goes to the next step alone, and the courier to any later one" do
    assert {:ok, %{key: "packed"}} = goes(:next, order("paid"), "packed")

    assert {:refuse, "The next step of this order is" <> _} =
             goes(:next, order("paid"), "shipped")

    assert {:ok, %{key: "delivered"}} = goes(:any, order("paid"), "delivered")
    assert {:refuse, _moved} = goes(:any, order("shipped"), "packed")
    assert {:refuse, _last} = goes(:next, order("delivered"), "packed")
    assert goes(:next, order("packed"), "packed") == :there
  end

  test "an order picked up has no Shipped" do
    pickup = order("packed", %{delivery: %{"pickup_point_id" => "1"}})
    assert %{key: "delivered"} = Path.next(@steps, pickup)
    assert Path.last?(@steps, pickup, "delivered")

    assert {:ok, %{key: "packed"}} =
             goes(:back, order("delivered", pickup |> Map.take([:delivery])), "delivered")
  end

  test "one that stands on a step that is off goes on from its place" do
    assert %{key: "packed"} = Path.next(@steps, order("own_gift"))
    refute "own_gift" in Enum.map(Path.of(@steps, order("paid")), & &1.key)
  end

  test "nobody moves one that is not paid, on hold or cancelled" do
    assert {:refuse, "This order is not paid yet."} =
             goes(:next, order("placed", %{payment_state: :awaiting}), "packed")

    assert {:refuse, "The money brings" <> _} =
             goes(:next, order("placed", %{payment_state: :awaiting}), "paid")

    assert {:ok, _step} = goes(:next, order("paid", %{payment_state: :on_delivery}), "packed")

    assert {:refuse, "This order is on hold" <> _} =
             goes(:next, order("paid", %{state: :on_hold}), "packed")

    assert {:refuse, "This order is cancelled."} =
             goes(:any, order("paid", %{state: :ended}), "packed")
  end

  test "a step back is one step, from where the person saw it, and never before the money" do
    assert {:ok, %{key: "packed"}} = goes(:back, order("shipped"), "shipped")
    assert {:refuse, "Somebody moved" <> _} = goes(:back, order("shipped"), "packed")
    assert {:refuse, "The money brought" <> _} = goes(:back, order("paid"), "paid")
    assert {:refuse, "The money brought" <> _} = goes(:back, order("placed"), "placed")
  end
end
