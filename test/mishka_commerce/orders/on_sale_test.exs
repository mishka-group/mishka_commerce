# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.OnSaleTest do
  # What a product keeps of its stock, as orders take it and give it back.
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue, only: [live: 3, money_of: 2, variant: 2]
  import MishkaCommerce.Test.Pay, only: [bought: 3]
  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.Shop, except: [orders: 1, paid: 3]
  import MishkaCommerce.Test.Stock

  alias MishkaCommerce.Orders.{Order, Placing}
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Test.{Orders, Provider, Shop}

  @on_sale {false, 5000}
  @sold_out {true, 5000}

  setup do
    world = shop() |> live(:mug, price: 5000) |> live(:bowl, price: 5000) |> stocked(:mug, 1)
    world = live(world, :box, parts: [mug: 1], price: 9000)
    Orders.real(world)
    %{world: world, bank: Provider.start()}
  end

  defp line(world, name) do
    %{id: id, product_id: product} = variant(world, name)
    costs = %{quantity: 1, unit_minor: 5000, total_minor: 5000}
    Map.merge(costs, %{reference: "#{name}", name: "A", product_id: product, variant_id: id})
  end

  defp waits(world, name, product \\ :mug),
    do: sold(world, name, paid: false, lines: [line(world, product)])

  defp cancels(world, name),
    do: MishkaCommerce.cancel_order(now(world, name), %{end_reason: "Changed mind"}, as(world))

  defp cancelled(world, name) do
    {:ok, _ended} = cancels(world, name)
    world
  end

  defp buys(world, more \\ %{}) do
    lines = [line(world, :mug)]

    opened(
      world,
      Map.merge(%{snapshot: bought(5000, "USD", %{email: "a@b.test", lines: lines})}, more)
    )
  end

  defp pays(world, bank, checkout) do
    %{provider_id: id} = Shop.paid(world, bank, checkout)
    drives(world)
    row(world, id)
  end

  test "an order of the last unit sells it out with its set, and a cancel brings both back", %{
    world: world
  } do
    world
    |> assert_kept(:mug, @on_sale)
    |> assert_kept(:box, {false, 9000})
    |> waits(:sale)
    |> assert_kept(:mug, @sold_out)
    |> assert_kept(:box, {true, 9000})
    |> cancelled(:sale)
    |> assert_kept(:mug, @on_sale)
    |> assert_kept(:box, {false, 9000})
  end

  test "an order of a set sells out its part", %{world: world} do
    world
    |> waits(:sale, :box)
    |> assert_kept(:mug, @sold_out)
    |> assert_kept(:box, {true, 9000})
    |> cancelled(:sale)
    |> assert_kept(:mug, @on_sale)
  end

  test "a price that moves while an order waits is there after the cancel", %{world: world} do
    world = waits(world, :sale)

    MishkaCommerce.reprice_variant!(
      variant(world, :mug),
      %{price: money_of(world, 4000)},
      as(world)
    )

    world
    |> assert_kept(:mug, {true, 4000})
    |> cancelled(:sale)
    |> assert_kept(:mug, {false, 4000})
  end

  @tag :capture_log
  test "the facts are written with the order and with its cancel, and taken back with them", %{
    world: world
  } do
    taken_back(world, fn -> waits(world, :sale) end, @sold_out)
    assert_kept(world, :mug, @on_sale)
    world = waits(world, :sale)
    taken_back(world, fn -> cancelled(world, :sale) end, @on_sale)
    assert_kept(world, :mug, @sold_out)
    assert now(world, :sale).state == :open
  end

  defp taken_back(world, fun, inside) do
    assert {:error, _taken_back} =
             Ash.transact(Order, fn ->
               fun.()
               assert_kept(world, :mug, inside)
               {:error, :taken_back}
             end)
  end

  test "an order that is refused at another line leaves the first on sale", %{world: world} do
    lines = [line(world, :mug), line(world, :bowl)]
    snapshot = snapshot(world, lines: lines, items_minor: 10_000, total_minor: 10_000)
    opts = [tenant: site_id(world)]
    assert {:refuse, sentence} = Placing.by_hand(Ash.UUIDv7.generate(), snapshot, opts)
    assert sentence =~ "not enough"
    world |> assert_kept(:mug, @on_sale) |> assert_kept(:bowl, @sold_out)
  end

  test "an order takes over what its checkout held", %{world: world, bank: bank} do
    {:ok, _hold} = hold(world, :ana, mug: 1)
    assert_kept(world, :mug, @sold_out)
    assert %{needs: nil} = pays(world, bank, buys(world, %{cart_id: id(world, :ana)}))
    assert_kept(world, :mug, @sold_out)
    assert_stock(world, :mug, on_shelf: 1, held: 1, to_sell: 0)
  end

  test "a payment after its time is over finds the unit sold, and has it once it is free", %{
    world: world,
    bank: bank
  } do
    {:ok, _hold} = hold(world, :ana, mug: 1)
    checkout = buys(world, %{cart_id: id(world, :ana)})
    world |> wait_out() |> assert_kept(:mug, @on_sale)

    world = world |> waits(:bens) |> assert_kept(:mug, @sold_out)
    payment = pays(world, bank, checkout)
    assert payment.needs
    assert_kept(world, :mug, @sold_out)
    assert {:error, _not_enough} = Pay.accept(payment, as(world))
    assert_kept(world, :mug, @sold_out)

    world |> cancelled(:bens) |> assert_kept(:mug, @on_sale)
    assert {:ok, %{order_id: "" <> _}} = Pay.accept(row(world, payment.provider_id), as(world))
    assert_kept(world, :mug, @sold_out)
  end

  test "money that comes for a cancelled order takes no unit", %{world: world, bank: bank} do
    world = waits(world, :sale)
    order = thing(world, :sale)
    {:ok, %{checkout: checkout}} = rest(world, %{id: order.id, total: usd(5000)})
    world |> cancelled(:sale) |> assert_kept(:mug, @on_sale)

    payment = pays(world, bank, checkout)
    assert %{needs: :order_ended} = payment
    assert_kept(world, :mug, @on_sale)
    {:ok, _payment} = sent_back(world, payment, as(world))
    assert_kept(world, :mug, @on_sale)
  end

  test "an order of one store leaves the same product of another as it is", %{world: world} do
    other = world() |> store(:tea) |> live(:mug, price: 5000) |> stocked(:mug, 1)
    world |> waits(:sale) |> assert_kept(:mug, @sold_out)
    assert_kept(other, :mug, @on_sale)
  end

  test "a test order moves nothing" do
    world = shop(world(), :kiln, mode: :test) |> live(:mug, price: 5000) |> stocked(:mug, 1)
    Orders.real(world)
    pays(world, Provider.start(), buys(world))
    assert [%{test: true}] = Ash.read!(Order, tenant: site_id(world), authorize?: false)
    assert_kept(world, :mug, @on_sale)
  end
end
