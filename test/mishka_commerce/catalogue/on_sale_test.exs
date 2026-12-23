# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.OnSaleTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Stock

  alias MishkaCommerce.Catalogue.{OnSale, Product}
  alias MishkaCommerce.Hooks.Doctor
  alias MishkaCommerce.{Repo, Stock}

  @glazes [%{name: "Glaze", values: ["Oat", "Moss"]}]
  @oat {:mug, %{"Glaze" => "Oat"}}
  @moss {:mug, %{"Glaze" => "Moss"}}

  setup do
    world = world() |> store(:kiln) |> person(:owner) |> live(:mug, price: 2800, options: @glazes)
    %{world: world |> live(:whisk, price: 900)}
  end

  defp kept(world, name) do
    %{id: id} = thing(world, name)
    product = Ash.get!(Product, id, tenant: site_id(world), authorize?: false)
    {product.sold_out, product.price_from}
  end

  defp assert_kept(world, name, facts) do
    assert kept(world, name) == facts
    assert_adds_up(world)
  end

  defp prices(world, product, minor) do
    variant = variant(world, elem(product, 0), elem(product, 1))
    MishkaCommerce.reprice_variant!(variant, %{price_minor: minor}, as(world))
    world
  end

  describe "the stock" do
    test "a product is sold out with its last variant, and back with its first unit", %{
      world: world
    } do
      world
      |> assert_kept(:mug, {true, 2800})
      |> stocked(@oat, 1)
      |> assert_kept(:mug, {false, 2800})
      |> stocked(@moss, 1)
      |> tap(&({:ok, _hold} = hold(&1, :ana, [{@oat, 1}])))
      |> assert_kept(:mug, {false, 2800})
      |> tap(&({:ok, _hold} = hold(&1, :ben, [{@moss, 1}])))
      |> assert_kept(:mug, {true, 2800})
    end

    test "a checkout that changes, ends, or runs out of time gives it back", %{world: world} do
      world = world |> stocked(:whisk, 1) |> stocked(@oat, 1)

      {:ok, _hold} = hold(world, :ana, whisk: 1)
      assert_kept(world, :whisk, {true, 900})
      {:ok, _hold} = hold(world, :ana, [{@oat, 1}])
      world |> assert_kept(:whisk, {false, 900}) |> assert_kept(:mug, {true, 2800})
      :ok = Stock.release(site_id(world), cart: id(world, :ana))
      assert_kept(world, :mug, {false, 2800})
      {:ok, _hold} = hold(world, :ben, whisk: 1)
      world |> wait_out() |> assert_kept(:whisk, {false, 900})
    end

    test "an order that takes, ships, changes and is canceled moves it each time", %{world: world} do
      world = stocked(world, :whisk, 2)
      site_id = site_id(world)
      order = id(world, {:order, :ana})

      {:ok, _hold} = take(world, :ana, whisk: 2)
      assert_kept(world, :whisk, {true, 900})
      {:ok, _hold} = Stock.retake(lines(world, whisk: 1), site_id, order: order)
      assert_kept(world, :whisk, {false, 900})
      {:ok, _hold} = Stock.retake(lines(world, whisk: 2), site_id, order: order)
      :ok = Stock.release(site_id, order: order)
      assert_kept(world, :whisk, {false, 900})
      {:ok, _hold} = take(world, :ben, whisk: 2)
      {:ok, [_ | _]} = ship(world, :ben, :parcel, whisk: 2)
      assert_kept(world, :whisk, {true, 900})

      {:ok, _moves} =
        Stock.unship(site_id, order: id(world, {:order, :ben}), shipment: id(world, :parcel))

      assert_kept(world, :whisk, {true, 900})
      :ok = Stock.release(site_id, order: id(world, {:order, :ben}))
      assert_kept(world, :whisk, {false, 900})
    end

    test "a return, a count of many and its undo", %{world: world} do
      world = stocked(world, :whisk, 1)
      opts = [tenant: site_id(world), authorize?: false]
      rows = for {name, units} <- [{:whisk, 0}, {@oat, 3}], do: counted(world, name, units)
      {:ok, group} = Stock.count(rows, opts)
      world |> assert_kept(:whisk, {true, 900}) |> assert_kept(:mug, {false, 2800})
      {:ok, _move} = Stock.undo(group, opts)
      world |> assert_kept(:whisk, {false, 900}) |> assert_kept(:mug, {true, 2800})
      source = {"return", id(world, :back)}
      {:ok, _moves} = Stock.put_back(lines(world, [{@oat, 1}]), site_id(world), source: source)
      assert_kept(world, :mug, {false, 2800})
    end

    test "units at two places are one stock", %{world: world} do
      world = world |> place(:attic) |> stocked(:whisk, 1, at: :attic) |> stocked(:whisk, 1)
      {:ok, _hold} = hold(world, :ana, whisk: 1)
      assert_kept(world, :whisk, {false, 900})
      {:ok, _hold} = hold(world, :ben, whisk: 1)
      assert_kept(world, :whisk, {true, 900})
    end

    test "a set is sold out with its scarcest part", %{world: world} do
      world = world |> stocked(@oat, 1) |> stocked(:whisk, 2)
      world = live(world, :box, parts: [whisk: 2], price: 3000)
      assert_kept(world, :box, {false, 3000})
      {:ok, _hold} = hold(world, :ana, whisk: 1)
      world |> assert_kept(:box, {true, 3000}) |> assert_kept(:whisk, {false, 900})
    end
  end

  describe "a save" do
    test "a price, and the set that follows it", %{world: world} do
      world = live(world, :box, parts: [whisk: 2], set_price_way: :parts, set_percent_off: 0)
      assert_kept(world, :box, {true, 1800})
      prices(world, {:whisk, nil}, 1000)
      world |> assert_kept(:whisk, {true, 1000}) |> assert_kept(:box, {true, 2000})
      world |> prices(@moss, 2100) |> assert_kept(:mug, {true, 2100})
    end

    test "one that stops counting is never sold out, nor is a set of it", %{world: world} do
      world = live(world, :box, parts: [whisk: 2], price: 3000)
      assert_kept(world, :box, {true, 3000})
      {:ok, saved} = save(world, :whisk, %{count_stock: false})
      assert {saved.sold_out, saved.price_from} == {false, 900}
      world |> assert_kept(:whisk, {false, 900}) |> assert_kept(:box, {false, 3000})
    end

    test "changes no version, and tells nobody that somebody edited it", %{world: world} do
      version = fn ->
        Ash.get!(Product, thing(world, :whisk).id, tenant: site_id(world), authorize?: false)
        |> Map.take([:version, :updated_at])
      end

      before = version.()
      world |> stocked(:whisk, 1) |> assert_kept(:whisk, {false, 900})
      assert version.() == before
    end
  end

  describe "set right" do
    defp spoil(world) do
      Repo.query!(
        "UPDATE mishka_commerce_products SET sold_out = NOT sold_out, price_from = 1 WHERE site_id = $1",
        [Ecto.UUID.dump!(site_id(world))]
      )

      world
    end

    test "a store that is off is found and mended alone", %{world: world} do
      other = world() |> store(:tea) |> live(:tin, price: 500) |> spoil()
      spoil(world)
      assert length(OnSale.off(site_id(world))) == 2

      event = [:mishka_cms, :commerce_catalogue, :on_sale_mended]
      ref = :telemetry_test.attach_event_handlers(self(), [event])
      site_id = site_id(world)
      assert OnSale.mend(site_id) == 2
      assert_received {^event, ^ref, %{products: 2}, %{site_id: ^site_id}}
      assert_kept(world, :mug, {true, 2800})
      assert length(OnSale.off(site_id(other))) == 1
      :ok = OnSale.mend_all()
      assert_kept(other, :tin, {true, 500})
    end

    test "check and repair finds it", %{world: world} do
      {:reply, %{checks: checks}} = Doctor.call(%{app: :mishka_commerce, checks: []})
      %{run: run, repair: %{run: repair}} = Enum.find(checks, &(&1.id == "on_sale"))
      assert run.(site_id(world), nil) == :ok
      spoil(world)
      assert {:problems, [%{text: text} = problem]} = run.(site_id(world), nil)
      assert text =~ "2 products say something else"
      assert {:ok, _words} = repair.(site_id(world), nil, problem)
      assert run.(site_id(world), nil) == :ok
    end
  end

  test "no person writes it, and no visitor asks whether a product is sold out", %{world: world} do
    assert {:error, _refused} =
             Ash.update(thing(world, :mug), %{}, [{:action, :system_on_sale} | as(world)])

    assert_raise Ash.Error.Invalid, fn ->
      Product
      |> Ash.Query.for_read(:public_read, %{}, tenant: site_id(world))
      |> Ash.Query.filter_input(%{sold_out: true})
      |> Ash.read!()
    end
  end

  defp counted(world, name, units) do
    %{id: id, to_sell: seen} = shelf(world, name)
    %{id: id, units: units, seen: seen}
  end
end
