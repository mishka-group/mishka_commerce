# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Parcels do
  @moduledoc """
  The verbs of a test about parcels (`MishkaCommerce.Test.World`), beside those of `MishkaCommerce.Test.Sales`:

      import MishkaCommerce.Test.Parcels

      world()
      |> store(:kiln)
      |> person(:packer)
      |> sold(:mug)
      |> packs(:first, :mug)
      |> does(:hand_over, :first)
      |> heard(:first, [[kind: :delivered]])
      |> assert_parcel(:first, :delivered)

  A parcel is kept under the name it is packed as.
  """

  import ExUnit.Assertions
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Delivery.{Follow, Tracking}
  alias MishkaCommerce.Test.{Catalogue, Sales, World}
  alias MishkaCommerce.Test.Kinds.AnyCourier

  @place %{
    name: "Mara Voss",
    line1: "214 Alder Street",
    city: "Portland",
    region: "OR",
    postcode: "97214",
    country: "US"
  }

  @doc """
  An order of the products `wanted` (`mug: 2`) with a made-up address, kept under `name`. Each piece costs 10.00 and weighs 300 g, and a line is called as its product.
  `facts` as in `MishkaCommerce.Test.Sales.sold/3`.
  """
  @spec bought(World.t(), atom(), keyword(), keyword()) :: World.t()
  def bought(world, name, wanted, facts \\ []) do
    lines =
      for {product, units} <- wanted do
        %{
          reference: to_string(product),
          name: to_string(product),
          quantity: units,
          variant_id: Catalogue.variant(world, product).id,
          weight_grams: 300,
          delivered: Keyword.get(facts, :delivery, :sent) != nil,
          unit: "10.00",
          total: "#{units * 10}.00"
        }
      end

    total = "#{Enum.sum_by(wanted, &elem(&1, 1)) * 10}.00"
    whole = [lines: lines, items: total, total: total, ship_to: @place]
    Sales.sold(world, name, Keyword.merge(whole, facts))
  end

  @doc "The person packs the order, all that is left or the lines `line: units` by their reference, as the parcel `name`."
  @spec packs(World.t(), atom(), atom(), keyword()) :: World.t()
  def packs(world, name, order, facts \\ []) do
    {pieces, facts} = Keyword.pop(facts, :pieces)
    %{id: id, lines: lines} = Sales.now(world, order)
    ids = Map.new(lines, &{to_string(&1.reference), &1.id})

    given =
      if pieces do
        [
          pieces:
            for({line, units} <- pieces, do: %{line_id: ids[to_string(line)], quantity: units})
        ]
      else
        []
      end

    act(world, "packs #{order}", fn world ->
      answer = MishkaCommerce.pack_order(id, Map.new(facts ++ given), as(world))
      with {:ok, parcel} <- answer, do: keep(world, name, parcel)
      answer
    end)
    |> kept(name)
  end

  defp keep(world, name, parcel), do: Process.put({__MODULE__, site_id(world), name}, parcel)

  defp kept(world, name) do
    case Process.delete({__MODULE__, site_id(world), name}) do
      nil -> world
      parcel -> thing(world, name, parcel)
    end
  end

  @doc "The person does `action` to the parcel kept under `name`, such as `:hand_over`."
  @spec does(World.t(), atom(), atom(), map()) :: World.t()
  def does(world, action, name, input \\ %{}) do
    act(world, "#{action} of #{name}", fn world ->
      Ash.update(thing(world, name), input, [action: action] ++ as(world))
    end)
  end

  @doc "The number of the test courier on the parcel, so it is followed (`MishkaCommerce.Test.Delivery.courier/2`)."
  @spec numbered(World.t(), atom(), String.t()) :: World.t()
  def numbered(world, name, number) do
    %{key: key} = AnyCourier.__contract_values__()
    does(world, :track, name, %{carrier: key, tracking_number: number})
  end

  @doc "What the courier of the parcel says of it: a list of scans, each now unless it says another `at:`."
  @spec heard(World.t(), atom(), [keyword()]) :: World.t()
  def heard(world, name, scans) do
    scans = Enum.map(scans, &Map.new([{:at, DateTime.utc_now()} | &1]))
    assert {:ok, _read} = world |> parcel(name) |> Tracking.write(scans)
    world
  end

  @doc "The parcel as it is in the table now, with its lines and what was heard of it."
  @spec parcel(World.t(), atom()) :: struct()
  def parcel(world, name) do
    MishkaCommerce.get_parcel!(thing(world, name).id,
      load: [:lines, :scans, :moves],
      tenant: site_id(world),
      authorize?: false
    )
  end

  @doc "All parcels of an order, the first one first."
  @spec parcels(World.t(), atom()) :: [struct()]
  def parcels(world, order), do: Follow.parcels(thing(world, order).id, site_id(world))

  @doc "The parcel is in this state."
  @spec assert_parcel(World.t(), atom(), atom()) :: World.t()
  def assert_parcel(world, name, state) do
    assert parcel(world, name).state == state
    world
  end
end
