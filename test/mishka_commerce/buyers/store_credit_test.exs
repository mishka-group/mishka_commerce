# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.StoreCreditTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers

  alias MishkaCommerce.{Amount, Buyers}
  alias MishkaCommerce.Buyers.StoreCredit
  alias MishkaCommerce.Repo

  defp shop, do: world() |> store(:kiln) |> person(:owner) |> customer(:mara)

  defp by_hand(world, facts),
    do: MishkaCommerce.change_credit_by_hand(thing(world, :mara).id, facts, as(world))

  defp usd(text), do: Amount.of("USD", text)

  defp said(%{amount: amount, balance_after: left}),
    do: {Amount.plain(amount), Amount.plain(left)}

  defp left(world), do: world |> thing(:mara) |> Buyers.credit() |> Amount.plain()

  test "a hand-made line has a reason, a source and who did it, and says what is left" do
    world =
      shop()
      |> act(
        "gives",
        &by_hand(&1, %{amount: usd("18.00"), reason: " Sorry  for the mug ", source: :gesture}),
        keep: :line
      )
      |> assert_ok()
      |> assert_announced("customers", :changed)

    %{id: owner} = person(world)

    assert %{
             kind: :by_hand,
             reason: "Sorry for the mug",
             actor_id: ^owner
           } = thing(world, :line)

    assert said(thing(world, :line)) == {"18.00", "18.00"}

    world =
      act(
        world,
        "takes",
        &by_hand(&1, %{way: :take, amount: usd("3.00"), reason: "Too much", source: :gift}),
        keep: :line
      )

    assert %{source: nil} = line = thing(world, :line)
    assert said(line) == {"-3.00", "15.00"}
    assert left(world) == "15.00"
    assert Amount.plain(known(world, :mara, [:credit]).credit) == "15.00"
  end

  test "what is not whole is refused, and nothing is written" do
    for {facts, why} <- [
          {%{amount: usd("1.00"), source: :gift}, "reason is required"},
          {%{amount: usd("1.00"), source: :gift, reason: "   "}, "reason is required"},
          {%{amount: usd("1.00"), reason: "x"}, "say where it comes from"},
          {%{source: :gift, reason: "x"}, "amount is required"},
          {%{amount: usd(0), source: :gift, reason: "x"}, "more than 0"},
          {%{amount: usd("-1.00"), source: :gift, reason: "x"}, "more than 0"},
          {%{amount: usd("1000000000000.01"), source: :gift, reason: "x"}, "amount"},
          {%{amount: usd("1.00"), source: :gift, reason: String.duplicate("a", 121)}, "reason"},
          {%{amount: usd("1.00"), way: :take, reason: "x"}, "no balance"},
          {%{amount: 100, source: :gift, reason: "x"}, "amount"},
          {%{amount: Amount.of("EUR", "1.00"), source: :gift, reason: "x"}, "another currency"}
        ] do
      shop()
      |> assert_unchanged(&act(&1, "tries #{inspect(facts)}", fn w -> by_hand(w, facts) end))
      |> assert_refused(why)
    end
  end

  test "more than what is left is refused with what is left" do
    shop()
    |> credit(:mara, "18.00")
    |> assert_unchanged(
      &act(&1, "takes too much", fn world ->
        by_hand(world, %{way: :take, amount: usd("18.01"), reason: "x"})
      end)
    )
    |> assert_refused("which is $18.00")
  end

  test "nobody writes the balance, the kind or the amount past the rules" do
    for field <- [:balance_after, :kind, :worth, :currency, :actor_id, :site_id] do
      shop()
      |> assert_unchanged(
        &act(&1, "sends #{field}", fn world ->
          by_hand(world, %{:amount => usd(1), :source => :gift, :reason => "x", field => 9_999})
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
    world = credit(shop(), :mara, "20.00")
    mara = thing(world, :mara)
    [order, refund] = [Ash.UUID.generate(), Ash.UUID.generate()]

    five = usd("5.00")
    two = usd("2.00")

    assert {:ok, %{kind: :spent} = line} = Buyers.spend_credit(mara, five, order)
    assert said(line) == {"-5.00", "15.00"}
    assert {:ok, line} = Buyers.refund_as_credit(mara, two, refund, order)
    assert said(line) == {"2.00", "17.00"}

    world
    |> act("pays the order again", fn _world -> Buyers.spend_credit(mara, five, order) end)
    |> assert_refused("taken already")
    |> act("refunds again", fn _world -> Buyers.refund_as_credit(mara, two, refund, order) end)
    |> assert_refused("already")

    assert left(world) == "17.00"
  end

  test "in a store that changed its currency the old credit is spent first" do
    world = credit(shop(), :mara, "18.00")
    Ash.Seed.update!(profile(world), %{currency: "EUR", goal: nil})

    world
    |> act("adds euros", &by_hand(&1, %{amount: Amount.of("EUR", 1), source: :gift, reason: "x"}))
    |> assert_refused("currency the store had before")
    |> act("takes euros", &by_hand(&1, %{way: :take, amount: Amount.of("EUR", 1), reason: "x"}))
    |> assert_refused("another currency than the balance")
    |> act("takes it", &by_hand(&1, %{way: :take, amount: usd("18.00"), reason: "Old money"}))
    |> assert_ok()
    |> act("adds euros", &by_hand(&1, %{amount: Amount.of("EUR", 1), source: :gift, reason: "x"}),
      keep: :line
    )
    |> then(fn world ->
      assert said(thing(world, :line)) == {"1.00", "1.00"}
      assert Buyers.credit(thing(world, :mara)).currency == :EUR
      assert known(world, :mara, [:credit]).credit.currency == :EUR
    end)
  end

  test "nine is less than ten, and a balance of dinars keeps its three places" do
    shop()
    |> credit(:mara, "9.00")
    |> assert_unchanged(
      &act(&1, "takes more", fn w ->
        by_hand(w, %{way: :take, amount: usd("10.00"), reason: "x"})
      end)
    )
    |> assert_refused("which is $9.00")

    world =
      world()
      |> store(:dar, currency: "KWD", goal: nil)
      |> customer(:mara)
      |> credit(:mara, "6.125")
      |> credit(:mara, "0.375")

    assert left(world) == "6.500"
  end

  test "the database keeps no line below zero or of two currencies" do
    world = credit(shop(), :mara, "5.00")
    line = StoreCredit |> Ash.read_first!(tenant: site_id(world), authorize?: false)

    for wrong <- ["('USD', -0.01)", "('EUR', 1)"] do
      assert {:error, %{postgres: %{constraint: "store_credit_" <> _}}} =
               Repo.query(
                 "UPDATE mishka_commerce_store_credits SET balance_after = #{wrong}::money_with_currency WHERE id = $1",
                 [Ecto.UUID.dump!(line.id)],
                 mode: :savepoint
               )
    end
  end

  test "another store cannot pay with it" do
    world = shop() |> credit(:mara, "18.00") |> store(:matcha)
    lifted = %{thing(world, :mara) | site_id: site_id(world)}

    world
    |> assert_unchanged(
      &act(&1, "spends", fn _w -> Buyers.spend_credit(lifted, usd(1), Ash.UUID.generate()) end)
    )
    |> assert_refused("not one of the store")
  end
end
