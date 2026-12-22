# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Changes.TellTest do
  use MishkaCommerce.Test.Case, async: true

  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.{Events, Test}
  alias MishkaCommerce.Resources.Changes.Tell
  alias MishkaCommerce.Test.Catalogue

  @keeper ["admin:dashboard:commerce:catalogue"]
  @paused Events.store_paused()

  test "a change that names no notice of ours, or no payload, does not compile" do
    assert {:ok, _opts} = Tell.init(notice: @paused, payload: :store)
    assert {:ok, _opts} = Tell.init(news: &List.wrap/1)
    assert {:error, _sentence} = Tell.init(notice: @paused)
    assert {:error, _sentence} = Tell.init(notice: Events.store_before_pause(), payload: :store)
    assert {:error, _sentence} = Tell.init([])
  end

  test "it is told after the outermost commit, and never when that is rolled back" do
    hidden = Events.product_updated()
    world = world() |> store(:kiln) |> person(:keeper, @keeper) |> Catalogue.live(:mug)
    mug = thing(world, :mug)
    Test.hear(store(world), hidden)
    hide = fn -> MishkaCommerce.hide_product!(mug, %{}, as(world)) end

    assert {:error, _rolled_back} =
             Ash.transact(Product, fn ->
               hide.()
               Ash.DataLayer.rollback(Product, :no)
             end)

    assert {:ok, %{status: :hidden}} =
             Ash.transact(Product, fn ->
               product = hide.()
               refute_received {:heard, ^hidden, _payload}
               product
             end)

    assert_receive {:heard, ^hidden, %{product: %{status: :hidden}}}
    refute_received {:heard, ^hidden, _payload}
  end
end
