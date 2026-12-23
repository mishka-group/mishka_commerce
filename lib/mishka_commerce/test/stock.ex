# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Stock do
  @moduledoc """
  The stock's verbs for a test that is a pipe (`MishkaCommerce.Test.World`), beside those of
  `MishkaCommerce.Test.Catalogue`:

      world()
      |> store(:kiln)
      |> live(:mug)
      |> stocked(:mug, 3)
      |> act("starts a checkout", &hold(&1, :ana, mug: 2))
      |> assert_stock(:mug, on_shelf: 3, held: 2, to_sell: 1)
      |> assert_adds_up()

  A product is named as it was kept, or as `{name, option values}`. A cart and an order are any name: their
  ids are made the first time (`id/2`), so nothing of those areas is needed. The rows go in through the
  stock's own actions, as the system.
  """

  import ExUnit.Assertions
  import MishkaCommerce.Test.Catalogue, only: [money_of: 2, variant: 2, variant: 3]
  import MishkaCommerce.Test.World

  alias AshOban.Test, as: Jobs
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.{OnSale, Product}
  alias MishkaCommerce.Stock
  alias MishkaCommerce.Stock.{BackInStockRequest, Check, Hold, Shelf, StockMark}
  alias MishkaCommerce.Test.World

  @numbers [:on_shelf, :held, :pre_ordered, :to_sell, :state, :coming, :waiting, :lasts, :live]

  @doc "Puts units on the shelf, in the Shop or at the place kept under `at:`."
  @spec stocked(World.t(), atom() | tuple(), pos_integer(), keyword()) :: World.t()
  def stocked(world, product, units, opts \\ []) do
    place = opts[:at] && thing(world, opts[:at]).id

    MishkaCommerce.change_stock!(
      shelf(world, product),
      %{units: units, kind: :start, location_id: place},
      system(world)
    )

    world
  end

  @doc "A place of the store besides the Shop, kept under `name`."
  @spec place(World.t(), atom(), String.t()) :: World.t()
  def place(world, name, called \\ "Storeroom"),
    do: thing(world, name, MishkaCommerce.add_place!(%{name: called}, system(world)))

  @doc "The Shop."
  @spec shop(World.t()) :: struct()
  def shop(world), do: Stock.Places.main(site_id(world))

  @doc "A product's variant as the Stock page sees it, with its numbers."
  @spec shelf(World.t(), atom() | tuple()) :: Shelf.t()
  def shelf(world, product),
    do: Ash.get!(Shelf, of(world, product).id, [{:load, @numbers} | system(world)])

  defp of(world, {name, values}), do: variant(world, name, values)
  defp of(world, name), do: variant(world, name)

  @doc "Lines of a cart or an order: `lines(world, mug: 2, box: 1)`."
  @spec lines(World.t(), keyword()) :: [map()]
  def lines(world, wanted),
    do: for({product, units} <- wanted, do: %{variant_id: of(world, product).id, quantity: units})

  @doc "The id of a cart, an order or a parcel of this test, the same each time it is named."
  @spec id(World.t(), term()) :: String.t()
  def id(world, name) do
    <<uuid::binary-16, _rest::binary>> =
      :crypto.hash(:sha256, "#{site_id(world)} #{inspect(name)}")

    Ecto.UUID.load!(uuid)
  end

  @doc "A checkout of the cart holds the lines."
  @spec hold(World.t(), atom(), keyword(), keyword()) :: {:ok, Hold.t()} | {:error, term()}
  def hold(world, cart, wanted, opts \\ []),
    do: Stock.hold(lines(world, wanted), site_id(world), [{:cart, id(world, cart)} | opts])

  @doc "The order of the cart takes the lines."
  @spec take(World.t(), atom(), keyword()) :: {:ok, Hold.t()} | {:error, term()}
  def take(world, cart, wanted) do
    Stock.take(lines(world, wanted), site_id(world),
      cart: id(world, cart),
      order: id(world, {:order, cart})
    )
  end

  @doc "A parcel of the cart's order leaves with the lines."
  @spec ship(World.t(), atom(), atom(), keyword()) :: {:ok, [struct()]} | {:error, term()}
  def ship(world, cart, parcel, wanted) do
    Stock.ship(lines(world, wanted), site_id(world),
      order: id(world, {:order, cart}),
      shipment: id(world, parcel)
    )
  end

  @doc "Lets the time of every checkout be over, and runs the job that ends them."
  @spec wait_out(World.t()) :: World.t()
  def wait_out(world) do
    Hold
    |> Ash.bulk_update!(:system_extend, %{expires_at: DateTime.add(DateTime.utc_now(), -1)},
      tenant: site_id(world),
      authorize?: false,
      strategy: :atomic
    )

    run_jobs(world)
  end

  @doc "Runs the jobs of the stock as the clock would."
  @spec run_jobs(World.t()) :: World.t()
  def run_jobs(world) do
    for job <- [
          {Hold, :release_expired},
          {StockMark, :look},
          {BackInStockRequest, :tell_back_in_stock}
        ] do
      assert %{failure: 0} = Jobs.schedule_and_run_triggers(job)
    end

    world
  end

  @doc "The numbers of a product's variant are these."
  @spec assert_stock(World.t(), atom() | tuple(), keyword()) :: World.t()
  def assert_stock(world, product, expected) do
    numbers = world |> shelf(product) |> Map.take(Keyword.keys(expected))
    assert numbers == Map.new(expected)
    world
  end

  @doc "What a product keeps of its variants: `{sold_out, price_from}` (`MishkaCommerce.Catalogue.OnSale`)."
  @spec kept(World.t(), atom()) :: {boolean(), Money.t() | nil}
  def kept(world, name) do
    %{sold_out: sold_out, price_from: price} =
      Ash.get!(Product, thing(world, name).id, system(world))

    {sold_out, price}
  end

  @doc "A product keeps this of its variants, its price as `money_of/2` takes one, and every number of the store adds up."
  @spec assert_kept(World.t(), atom(), {boolean(), String.t() | integer() | nil}) :: World.t()
  def assert_kept(world, name, facts) do
    {sold_out, price} = facts
    assert {is_sold_out, is_price} = kept(world, name)
    assert is_sold_out == sold_out
    assert Amount.same?(is_price, money_of(world, price)), "from #{inspect(is_price)}"
    assert_adds_up(world)
  end

  @doc "Every number of the store is what its moves and its holds come to, and every product keeps what its variants do."
  @spec assert_adds_up(World.t()) :: World.t()
  def assert_adds_up(world) do
    assert Check.drift(site_id(world)) == []
    assert OnSale.off(site_id(world)) == []
    world
  end

  defp system(world), do: [tenant: site_id(world), authorize?: false]
end
