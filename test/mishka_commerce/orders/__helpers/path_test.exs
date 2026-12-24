# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Helpers.PathTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Amount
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

  defp usd(amount), do: Amount.of("USD", amount)

  defp order(at, more \\ %{}) do
    %{step_key: at, state: :open, payment_state: :paid, delivery: nil}
    |> Map.merge(%{total: usd(50), paid: usd(50), goes_on_unpaid_at: nil})
    |> Map.merge(more)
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

  test "nobody moves one that is not paid, on hold or canceled" do
    assert {:refuse, "This order is not paid yet."} =
             goes(:next, order("placed", %{payment_state: :awaiting}), "packed")

    assert {:refuse, "The money brings" <> _} =
             goes(:next, order("placed", %{payment_state: :awaiting}), "paid")

    assert {:ok, _step} = goes(:next, order("paid", %{payment_state: :on_delivery}), "packed")

    assert {:refuse, "This order is on hold" <> _} =
             goes(:next, order("paid", %{state: :on_hold}), "packed")

    assert {:refuse, "This order is canceled."} =
             goes(:any, order("paid", %{state: :ended}), "packed")
  end

  test "a part of the money moves nothing, until a person says so" do
    part = %{payment_state: :part_paid, paid: usd("0.01")}
    assert {:refuse, sentence} = goes(:next, order("paid", part), "packed")
    assert sentence =~ "49.99" and sentence =~ "50.00"
    assert {:refuse, _short} = goes(:any, order("placed", part), "shipped")

    assert {:refuse, _short} =
             goes(:next, order("paid", %{part | payment_state: :partly_refunded}), "packed")

    said = Map.put(part, :goes_on_unpaid_at, DateTime.utc_now())
    assert {:ok, _step} = goes(:next, order("paid", said), "packed")
    assert {:ok, _step} = goes(:next, order("paid", %{payment_state: :partly_refunded}), "packed")
  end

  test "what was shipped is delivered, though its money went back or is short" do
    for state <- [:refunded, :part_paid],
        do:
          assert(
            {:ok, _step} =
              goes(
                :any,
                order("shipped", %{payment_state: state, paid: usd("0.01")}),
                "delivered"
              )
          )
  end

  test "a step back is one step, from where the person saw it, and never before the money" do
    assert {:ok, %{key: "packed"}} = goes(:back, order("shipped"), "shipped")
    assert {:refuse, "Somebody moved" <> _} = goes(:back, order("shipped"), "packed")
    assert {:refuse, "The money brought" <> _} = goes(:back, order("paid"), "paid")
    assert {:refuse, "The money brought" <> _} = goes(:back, order("placed"), "placed")
  end
end
