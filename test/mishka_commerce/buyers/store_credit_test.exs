# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.StoreCreditTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers

  alias MishkaCommerce.Buyers
  alias MishkaCommerce.Buyers.StoreCredit

  defp shop, do: world() |> store(:kiln) |> person(:owner) |> customer(:mara)

  defp by_hand(world, facts),
    do: MishkaCommerce.change_credit_by_hand(thing(world, :mara).id, facts, as(world))

  defp left(world), do: Buyers.credit(thing(world, :mara)).minor

  test "a hand-made line has a reason, a source and who did it, and says what is left" do
    world =
      shop()
      |> act(
        "gives",
        &by_hand(&1, %{amount: 1800, reason: " Sorry  for the mug ", source: :gesture}),
        keep: :line
      )
      |> assert_ok()
      |> assert_announced("customers", :changed)

    %{id: owner} = person(world)

    assert %{
             amount_minor: 1800,
             balance_after_minor: 1800,
             currency: "USD",
             kind: :by_hand,
             reason: "Sorry for the mug",
             actor_id: ^owner
           } = thing(world, :line)

    world =
      act(
        world,
        "takes",
        &by_hand(&1, %{way: :take, amount: 300, reason: "Too much", source: :gift}),
        keep: :line
      )

    assert %{amount_minor: -300, balance_after_minor: 1500, source: nil} = thing(world, :line)
    assert left(world) == 1500
    assert known(world, :mara, [:credit_minor]).credit_minor == 1500
  end

  test "what is not whole is refused, and nothing is written" do
    for {facts, why} <- [
          {%{amount: 100, source: :gift}, "reason is required"},
          {%{amount: 100, source: :gift, reason: "   "}, "reason is required"},
          {%{amount: 100, reason: "x"}, "say where it comes from"},
          {%{source: :gift, reason: "x"}, "amount is required"},
          {%{amount: 0, source: :gift, reason: "x"}, "more than zero"},
          {%{amount: -100, source: :gift, reason: "x"}, "more than zero"},
          {%{amount: 1_000_000_000_000, source: :gift, reason: "x"}, "amount"},
          {%{amount: 100, source: :gift, reason: String.duplicate("a", 121)}, "reason"},
          {%{amount: 100, way: :take, reason: "x"}, "no balance"}
        ] do
      shop()
      |> assert_unchanged(&act(&1, "tries #{inspect(facts)}", fn w -> by_hand(w, facts) end))
      |> assert_refused(why)
    end
  end

  test "more than what is left is refused with what is left" do
    shop()
    |> credit(:mara, 1800)
    |> assert_unchanged(
      &act(&1, "takes too much", fn world ->
        by_hand(world, %{way: :take, amount: 1801, reason: "x"})
      end)
    )
    |> assert_refused("which is $18.00")
  end

  test "nobody writes the balance, the kind or the amount past the rules" do
    for field <- [:balance_after_minor, :kind, :amount_minor, :currency, :actor_id, :site_id] do
      shop()
      |> assert_unchanged(
        &act(&1, "sends #{field}", fn world ->
          by_hand(world, %{:amount => 1, :source => :gift, :reason => "x", field => 9_999})
        end)
      )
      |> assert_refused()
    end
  end

  test "a line is never changed nor deleted" do
    actions = Ash.Resource.Info.actions(StoreCredit)
    assert Enum.filter(actions, &(&1.type in [:update, :destroy])) == []
  end

  test "an order takes its credit once, and a refund gives once" do
    world = credit(shop(), :mara, 2000)
    mara = thing(world, :mara)
    [order, refund] = [Ash.UUID.generate(), Ash.UUID.generate()]

    assert {:ok, %{amount_minor: -500, kind: :spent}} = Buyers.spend_credit(mara, 500, order)
    assert {:ok, %{amount_minor: 200}} = Buyers.refund_as_credit(mara, 200, refund, order)

    world
    |> act("pays the order again", fn _world -> Buyers.spend_credit(mara, 500, order) end)
    |> assert_refused("taken already")
    |> act("refunds again", fn _world -> Buyers.refund_as_credit(mara, 200, refund, order) end)
    |> assert_refused("already")

    assert left(world) == 1700
  end

  test "in a store that changed its currency the old credit is spent first" do
    world = credit(shop(), :mara, 1800)
    Ash.Seed.update!(profile(world), %{currency: "EUR", goal: nil})

    world
    |> act("adds euros", &by_hand(&1, %{amount: 100, source: :gift, reason: "x"}))
    |> assert_refused("currency the store had before")
    |> act("takes it away", &by_hand(&1, %{way: :take, amount: 1800, reason: "Old money"}))
    |> assert_ok()
    |> act("adds euros", &by_hand(&1, %{amount: 100, source: :gift, reason: "x"}), keep: :line)
    |> then(&assert thing(&1, :line).currency == "EUR")
  end

  test "another store cannot pay with it" do
    world = shop() |> credit(:mara, 1800) |> store(:matcha)
    lifted = %{thing(world, :mara) | site_id: site_id(world)}

    world
    |> assert_unchanged(
      &act(&1, "spends", fn _w -> Buyers.spend_credit(lifted, 1, Ash.UUID.generate()) end)
    )
    |> assert_refused("not one of the store")
  end
end
