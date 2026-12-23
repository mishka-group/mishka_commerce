# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.OnSaleAtOnceTest do
  # No sandbox: each buyer has a connection of their own, and what they do is committed.
  use ExUnit.Case, async: false

  import MishkaCommerce.Test.Catalogue, only: [live: 3, money_of: 2, save: 3, variant: 2]
  import MishkaCommerce.Test.Pay, only: [bought: 3, payments: 1]
  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.Stock
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Orders.Placing
  alias MishkaCommerce.Test.{AtOnce, Orders, Provider, Shop}

  @rounds 5

  defp shop do
    world = world() |> store(:kiln) |> person(:owner)
    world = world |> live(:mug, price: 5000) |> live(:bowl, price: 5000)
    live(world, :box, parts: [mug: 1, bowl: 1], price: 9000)
  end

  defp line(world, name) do
    %{id: id, product_id: product} = variant(world, name)
    costs = %{quantity: 1, unit_minor: 5000, total_minor: 5000}
    Map.merge(costs, %{reference: "#{name}", name: "A", product_id: product, variant_id: id})
  end

  defp orders(world, names) do
    lines = Enum.map(names, &line(world, &1))
    total = 5000 * length(lines)
    snapshot = snapshot(world, lines: lines, items_minor: total, total_minor: total)
    Placing.by_hand(Ash.UUIDv7.generate(), snapshot, tenant: site_id(world))
  end

  defp cancels(world, order),
    do: MishkaCommerce.cancel_order(order, %{end_reason: "Changed mind"}, as(world))

  test "two buyers at the last unit: one has it, and it is sold out until that one cancels" do
    AtOnce.committed(fn ->
      world = shop() |> stocked(:mug, 1) |> stocked(:bowl, 1)

      for _round <- 1..@rounds do
        answers = AtOnce.run(2, fn _n -> orders(world, [:mug]) end)
        assert [order] = for({:ok, order} <- answers, do: order)
        assert [_not_enough] = for({:refuse, sentence} <- answers, do: sentence)
        world |> assert_kept(:mug, {true, 5000}) |> assert_kept(:box, {true, 9000})

        {:ok, _ended} = cancels(world, order)
        world |> assert_kept(:mug, {false, 5000}) |> assert_kept(:box, {false, 9000})
      end
    end)
  end

  test "two who paid for the last unit: one order, and one payment that waits" do
    AtOnce.committed(fn ->
      world = Shop.shop() |> live(:mug, price: 5000) |> stocked(:mug, 1)
      Orders.real(world)
      bank = Provider.start()

      ids =
        for _n <- 1..2 do
          lines = [line(world, :mug)]
          facts = %{snapshot: bought(5000, "USD", %{email: "a@b.test", lines: lines})}
          Provider.pay(bank, Shop.opened(world, facts).checkout_id)
        end

      AtOnce.run(2, fn n -> Provider.tell(world, bank, Enum.at(ids, n - 1)) end)
      Shop.drives(world)
      assert [_order] = MishkaCommerce.list_orders!(as(world))
      assert [_waits] = world |> payments() |> Enum.filter(& &1.needs)
      assert_kept(world, :mug, {true, 5000})
    end)
  end

  test "a cancel and a buyer who wants its unit leave the shelf as the last of them did" do
    AtOnce.committed(fn ->
      world = stocked(shop(), :mug, 1)
      {:ok, first} = orders(world, [:mug])

      for _round <- 1..@rounds, reduce: first do
        order ->
          AtOnce.run(2, fn
            1 -> {:ok, _ended} = cancels(world, order)
            2 -> orders(world, [:mug])
          end)
          |> then(fn [_cancelled, answer] -> next(world, answer) end)
      end
    end)
  end

  defp next(world, {:ok, order}) do
    assert_kept(world, :mug, {true, 5000})
    order
  end

  defp next(world, {:refuse, _not_enough}) do
    assert_kept(world, :mug, {false, 5000})
    {:ok, order} = orders(world, [:mug])
    order
  end

  test "orders in every order of their lines, cancels, a price and a save meet no deadlock" do
    AtOnce.committed(fn ->
      world = shop() |> stocked(:mug, 3) |> stocked(:bowl, 3)

      parts =
        for name <- [:bowl, :mug], do: %{part_variant_id: variant(world, name).id, quantity: 1}

      for round <- 1..@rounds do
        price = 5000 + round
        world = read_again(world, :box)

        [one, two, three | _saved] =
          AtOnce.run(5, fn
            1 -> orders(world, [:mug, :bowl])
            2 -> orders(world, [:bowl, :mug])
            3 -> orders(world, [:box])
            4 -> prices(world, :mug, price)
            5 -> {:ok, _set} = save(world, :box, %{content: %{parts: parts}})
          end)

        assert [{:ok, _}, {:ok, _}, {:ok, _}] = [one, two, three]
        world |> assert_kept(:mug, {true, price}) |> assert_kept(:box, {true, 9000})

        AtOnce.run(4, fn
          4 ->
            prices(world, :bowl, price)

          n ->
            {:ok, _ended} =
              [one, two, three] |> Enum.at(n - 1) |> elem(1) |> then(&cancels(world, &1))
        end)

        world |> assert_kept(:mug, {false, price}) |> assert_kept(:bowl, {false, price})
      end
    end)
  end

  defp read_again(world, name) do
    %{id: id} = thing(world, name)
    thing(world, name, Ash.get!(Product, id, tenant: site_id(world), authorize?: false))
  end

  defp prices(world, name, minor),
    do:
      MishkaCommerce.reprice_variant!(
        variant(world, name),
        %{price: money_of(world, minor)},
        as(world)
      )
end
