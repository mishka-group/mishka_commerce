# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.FiguresTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Stock

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Stock.Figures

  @costs [variants: [%{price: 2000, cost: 500}]]

  defp figures(world), do: world |> person() |> Figures.of()

  test "a store's numbers: units, holds, what is sold out or low, and what comes" do
    world =
      world()
      |> store(:kiln)
      |> live(:mug)
      |> live(:bowl)
      |> live(:vase)
      |> live(:box, type: :set, parts: [mug: 2])
      |> draft(:pot)
      |> stocked(:mug, 20)
      |> stocked(:bowl, 2)
      |> act("a checkout starts", &hold(&1, :ana, mug: 3))
      |> person(:owner)

    {:ok, _batch} =
      MishkaCommerce.expect_batch(
        %{
          name: "Firing",
          arrives_in: 3,
          lines: [%{variant_id: shelf(world, :vase).id, quantity: 8}]
        },
        as(world)
      )

    assert %{
             variants: 5,
             sets: 1,
             to_sell: 19,
             held: 3,
             sold_out: 1,
             low: 1,
             coming: 8,
             batches: 1
           } =
             numbers = figures(world)

    assert {numbers.next_in, numbers.stores} == {3, nil}
    assert {numbers.reorder, numbers.waiting, numbers.holding} == {1, 0, 1}
  end

  test "an empty store has zeros" do
    assert %{variants: 0, to_sell: 0, held: 0, coming: 0, batches: 0, next_in: nil} =
             world() |> store(:kiln) |> person(:owner) |> figures()
  end

  test "what the stock cost is for whoever keeps the catalogue" do
    world = world() |> store(:kiln) |> live(:mug, @costs) |> stocked(:mug, 4)

    assert %{worth: nil} =
             world |> person(:stock, ["admin:dashboard:commerce:stock"]) |> figures()

    assert %{worth: %{money: money, without_rate: 0}} = world |> person(:owner) |> figures()
    assert Amount.words(money) == "$20.00"
  end

  test "what a full shelf of the dearest things cost in rial is counted to the end" do
    most = to_string(Amount.most())

    world =
      world()
      |> store(:tehran, currency: "IRR")
      |> live(:car, variants: [%{price: most, cost: most}])
      |> live(:van, variants: [%{price: most, cost: "9.00"}])
      |> live(:pen, variants: [%{price: "10", cost: "0.01"}])
      |> stocked(:car, 90_000)
      |> stocked(:van, 10_000)
      |> stocked(:pen, 1)
      |> person(:owner)

    assert %{worth: %{money: money}} = figures(world)
    assert Amount.plain(money) == "90000000000090000.01"
  end

  test "for every store it is in dollars, and says how many stores have no rate" do
    world =
      world()
      |> store(:tea, currency: "JPY")
      |> live(:mug, @costs)
      |> stocked(:mug, 4)
      |> store(:kiln)
      |> live(:mug, @costs)
      |> stocked(:mug, 4)
      |> person(:master)

    assert %{to_sell: 8, worth: %{money: money, without_rate: 1}} = figures(world)
    assert Amount.words(money) == "$20.00"
  end
end
