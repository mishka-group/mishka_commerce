# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Offers do
  @moduledoc """
  The offers' verbs for a test that is a pipe (`MishkaCommerce.Test.World`):

      import MishkaCommerce.Test.Offers

      world()
      |> store(:kiln)
      |> customer(:mara)
      |> discount(:spring, code: "SPRING10", percent: 10)
      |> buys(:first, "SPRING10", by: :mara)
      |> assert_ok()
      |> cancels(:first)

  A discount is a code for 10% off that starts now, unless the facts say another. `buys/4` prices a cart of one line of
  48.00 with a delivery of 7.00 and takes the uses in a transaction, as an order does. The buyer typed their email, unless `named: true`.
  """

  import MishkaCommerce.Test.Factory
  import MishkaCommerce.Test.World

  require Ash.Query

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.Segment
  alias MishkaCommerce.Money, as: Old
  alias MishkaCommerce.Offers
  alias MishkaCommerce.Offers.{Cart, Discount, DiscountUse}
  alias MishkaCommerce.Test.World

  @load [:state, :code, :batch, :batch_count, :segment]

  @doc "A discount of the current store, kept under `name`. Its code is one no other test uses."
  @spec discount(World.t(), atom(), keyword()) :: World.t()
  def discount(world, name, facts \\ []) do
    word = name |> to_string() |> String.replace("_", " ") |> String.capitalize()
    known = %{name: word, kind: "percent", percent: 10, code: code(), once_per_customer: false}

    world
    |> thing(name, create!(world, Discount, known |> Map.merge(Map.new(facts)) |> paid(world)))
    |> again(name)
  end

  @doc "The facts of a discount, an amount said as text (`\"5.00\"`) in the currency of the store."
  @spec paid(map(), World.t()) :: map()
  def paid(facts, world),
    do: in_currency(facts, [:amount, :cart_from], store(world).profile.currency)

  defp in_currency(facts, names, currency) do
    for {name, "" <> text} <- Map.take(facts, names),
        into: facts,
        do: {name, Amount.of(currency, text)}
  end

  @doc "A code no other test uses."
  @spec code() :: String.t()
  def code, do: "T" <> (System.unique_integer([:positive]) |> Integer.to_string(36))

  @doc "Reads the discount kept under `name` again, with its state and its codes."
  @spec again(World.t(), atom()) :: World.t()
  def again(world, name) do
    id = thing(world, name).id
    thing(world, name, MishkaCommerce.get_discount!(id, [load: @load] ++ system(world)))
  end

  @doc """
  A segment of the current store, kept under `name`, with conditions such as `[{"tag", "has", "Studio"}]`.
  """
  @spec segment(World.t(), atom(), [{String.t(), String.t(), term()}]) :: World.t()
  def segment(world, name, conditions) do
    rows =
      for {field, op, value} <- conditions,
          do: %{"field" => field, "op" => op, "value" => value}

    word = name |> to_string() |> String.replace("_", " ") |> String.capitalize()
    thing(world, name, create!(world, Segment, %{name: word, conditions: rows}))
  end

  @doc """
  A cart of the store's own currency. `facts` are the cart's, an amount as text (`"48.00"`); `costs:` is what its one line
  costs.
  """
  @spec cart(World.t(), keyword()) :: Cart.t()
  def cart(world, facts \\ []) do
    {costs, facts} = Keyword.pop(facts, :costs, "48")
    known = [currency: store(world).profile.currency, delivery: "7"]
    facts = known |> Keyword.merge(facts) |> Map.new()
    lines = Map.get(facts, :lines, [%{id: "line", unit: costs, quantity: 1}])
    lines = Enum.map(lines, &in_currency(&1, [:unit], facts.currency))

    {:ok, cart} =
      facts
      |> in_currency([:delivery], facts.currency)
      |> Map.put(:lines, lines)
      |> Cart.builder()

    cart
  end

  @doc """
  The price of `cart/2` with a code. `by:` names the customer; the rest is `MishkaCommerce.Offers.price/3`'s. Each price is
  of another visitor with no address, unless `visitor:` and `address:` say them.
  """
  @spec price(World.t(), String.t() | nil, keyword()) :: Offers.Applied.t()
  def price(world, code, opts \\ []) do
    {by, opts} = Keyword.pop(opts, :by)
    {facts, opts} = Keyword.pop(opts, :cart, [])
    customer = by && thing(world, by)

    world
    |> cart(facts)
    |> Offers.price(
      site_id(world),
      Keyword.merge(
        [
          code: code,
          customer: customer,
          orders_before: 0,
          visitor: Ash.UUID.generate(),
          address: nil
        ],
        opts
      )
    )
  end

  @doc "Places an order of `cart/2` with a code, kept under `name`: the applied discounts and the uses it took."
  @spec buys(World.t(), atom(), String.t() | nil, keyword()) :: World.t()
  def buys(world, name, code, opts) do
    act(
      world,
      "orders #{name}",
      fn world ->
        facts = Keyword.get(opts, :cart, [])
        order(price(world, code, opts), thing(world, opts[:by]), cart(world, facts), opts)
      end,
      keep: name
    )
  end

  @doc """
  The use of an order of a price, in a transaction as the order's own is. An order is counted by the discounts it used, and one
  that was cancelled is not.
  """
  @spec order(Offers.Applied.t(), struct(), Cart.t(), keyword()) ::
          {:ok, map()} | {:refuse, String.t()}
  def order(applied, %{site_id: site_id} = customer, cart, opts \\ []) do
    order = %{
      id: Ash.UUIDv7.generate(),
      customer: customer,
      named: Keyword.get(opts, :named, false),
      cart: cart,
      sales_minor: Old.from_pay(applied.total).minor,
      orders_before: &orders_of(&1, site_id)
    }

    DiscountUse
    |> Ash.transact(fn ->
      case Offers.take(applied, order, site_id) do
        {:ok, uses} -> Map.merge(order, %{applied: applied, uses: uses})
        {:refuse, sentence} -> {:error, sentence}
      end
    end)
    |> case do
      {:ok, order} -> {:ok, order}
      {:error, %{error: sentence}} when is_binary(sentence) -> {:refuse, sentence}
    end
  end

  defp orders_of(customer_ids, site_id) do
    DiscountUse
    |> Ash.Query.filter(customer_id in ^customer_ids and is_nil(returned_at))
    |> Ash.count!(tenant: site_id, authorize?: false)
  end

  @doc "Cancels the order kept under `name`."
  @spec cancels(World.t(), atom()) :: World.t()
  def cancels(world, name) do
    act(world, "cancels #{name}", fn world ->
      cancel(thing(world, name).id, site_id(world))
    end)
  end

  @doc "Gives an order's uses back, in a transaction as the cancel's own is."
  @spec cancel(String.t(), String.t()) :: {:ok, non_neg_integer()}
  def cancel(order_id, site_id) do
    {:ok, answer} = Ash.transact(DiscountUse, fn -> Offers.give_back(order_id, site_id) end)
    answer
  end

  defp system(world), do: [tenant: site_id(world), authorize?: false]
end
