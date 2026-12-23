# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.AtOnceTest do
  # No sandbox: each person has a connection of their own, and what they do is committed.
  use ExUnit.Case, async: false

  import MishkaCommerce.Test.Buyers
  import MishkaCommerce.Test.World

  alias MishkaCmsCore.Test.Factory, as: Core
  alias MishkaCommerce.{Amount, Buyers}
  alias MishkaCommerce.Buyers.{Customer, StoreCredit}
  alias MishkaCommerce.Test.AtOnce

  defp usd(text), do: Amount.of("USD", text)

  defp done(answers), do: Enum.count(answers, &match?({:ok, _row}, &1))

  defp rows(world, resource), do: Ash.read!(resource, tenant: site_id(world), authorize?: false)

  test "eight orders that spend the last credit at once leave nothing below zero" do
    AtOnce.committed(fn ->
      world = world() |> store(:kiln) |> customer(:mara) |> credit(:mara, "10.00")
      mara = thing(world, :mara)

      answers =
        AtOnce.run(8, fn _n -> Buyers.spend_credit(mara, usd("3.00"), Ash.UUID.generate()) end)

      assert done(answers) == 3
      assert Amount.plain(Buyers.credit(mara)) == "1.00"

      # Each line was counted against the one before it.
      left = world |> rows(StoreCredit) |> Enum.map(& &1.balance_after) |> Enum.sort(Amount)
      assert Enum.map(left, &Amount.plain/1) == ["1.00", "4.00", "7.00", "10.00"]
    end)
  end

  test "one order that pays twice at once pays once" do
    AtOnce.committed(fn ->
      world = world() |> store(:kiln) |> customer(:mara) |> credit(:mara, "10.00")
      order_id = Ash.UUID.generate()

      answers =
        AtOnce.run(5, fn _n -> Buyers.spend_credit(thing(world, :mara), usd("1.00"), order_id) end)

      assert done(answers) == 1
      assert Amount.plain(Buyers.credit(thing(world, :mara))) == "9.00"
    end)
  end

  test "two staff who merge the same two both ways leave one customer and all of the credit" do
    AtOnce.committed(fn ->
      world =
        world()
        |> store(:kiln)
        |> person(:owner)
        |> customer(:mara, credit: "5.00")
        |> customer(:old_mara, credit: "7.00")

      ways = %{1 => {:mara, :old_mara}, 2 => {:old_mara, :mara}}

      answers =
        AtOnce.run(2, fn n ->
          {kept, other} = ways[n]
          MishkaCommerce.merge_customer(thing(world, kept), thing(world, other).id, as(world))
        end)

      assert done(answers) == 1

      assert [%{credit: left}] = MishkaCommerce.list_customers!([load: [:credit]] ++ as(world))
      assert Amount.plain(left) == "12.00"

      assert world |> rows(Customer) |> Enum.count(& &1.merged_into_id) == 1
    end)
  end

  test "a spend and a merge at once lose no credit, whoever is first" do
    AtOnce.committed(fn ->
      world =
        world()
        |> store(:kiln)
        |> person(:owner)
        |> customer(:mara)
        |> customer(:old_mara, credit: "7.00")

      [_merged, spent] =
        AtOnce.run(2, fn
          1 ->
            MishkaCommerce.merge_customer(
              thing(world, :mara),
              thing(world, :old_mara).id,
              as(world)
            )

          2 ->
            Buyers.spend_credit(thing(world, :old_mara), usd("2.00"), Ash.UUID.generate())
        end)

      left = world |> rows(StoreCredit) |> Enum.map(&{&1.amount, 1}) |> Amount.sum()
      assert Amount.plain(left) == if(match?({:ok, _line}, spent), do: "5.00", else: "7.00")
      assert Amount.same?(Buyers.credit(thing(world, :mara)), left)
    end)
  end

  test "five checkouts with one new email make one customer" do
    AtOnce.committed(fn ->
      world = store(world(), :kiln)
      typed = %{email: Core.unique_email("mara"), name: "Mara"}
      answers = AtOnce.run(5, fn _n -> Buyers.enter(typed, site_id(world)) end)

      assert done(answers) == 5
      assert answers |> Enum.uniq_by(fn {:ok, %{id: id}} -> id end) |> length() == 1
      assert [_one] = rows(world, Customer)
    end)
  end

  test "five who tag at once all find their tag" do
    AtOnce.committed(fn ->
      world = world() |> store(:kiln) |> person(:owner) |> customer(:mara)

      answers =
        AtOnce.run(5, &MishkaCommerce.tag_customer(thing(world, :mara), "tag #{&1}", as(world)))

      assert done(answers) == 5
      assert length(known(world, :mara).tags) == 5
    end)
  end
end
