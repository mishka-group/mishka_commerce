# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Sales do
  @moduledoc """
  The verbs of a test about orders (`MishkaCommerce.Test.World`): what was sold, and how far it is.

      import MishkaCommerce.Test.Sales

      world()
      |> store(:kiln)
      |> person(:packer)
      |> sold(:mug_for_mara)
      |> moves(:mug_for_mara, "packed")
      |> assert_ok()
      |> assert_at(:mug_for_mara, "packed")

  `sold/3` writes a paid order as the shop does by hand, with a payment a provider told of, so nothing asks a provider. An order
  of the checkout, with its attempt, is made by `MishkaCommerce.Pay.checkout/2`.
  """

  import ExUnit.Assertions
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.{Money, Pay}
  alias MishkaCommerce.Orders.{Counting, Flow, Placing}
  alias MishkaCommerce.Pay.{Payment, Tenant}
  alias MishkaCommerce.Test.World

  @doc """
  An order of the current store, kept under `name`. `facts` are those of `snapshot/2`; `paid: false` leaves the money out.
  """
  @spec sold(World.t(), atom(), keyword()) :: World.t()
  def sold(world, name, facts \\ []) do
    {paid?, facts} = Keyword.pop(facts, :paid, true)
    id = Ash.UUIDv7.generate()
    {:ok, order} = Placing.by_hand(id, snapshot(world, facts), tenant: site_id(world))
    if paid?, do: pay(world, order)
    thing(world, name, now(world, order))
  end

  @doc """
  What a buyer buys: one mug for `minor:` (5000), or the `lines:`, sent by post. Whatever else a snapshot has is taken as it is.
  """
  @spec snapshot(World.t(), keyword()) :: Snapshot.t()
  def snapshot(world, facts \\ []) do
    {minor, facts} = Keyword.pop(facts, :minor, 5000)
    line = %{reference: "one", name: "Mug", quantity: 1, unit_minor: minor, total_minor: minor}

    {:ok, snapshot} =
      %{
        currency: store(world).profile.currency,
        email: "mara@example.com",
        lines: [line],
        ship_to: %{country: "US"},
        delivery: %{key: "rate:post", name: "By post"},
        items_minor: minor,
        total_minor: minor
      }
      |> Map.merge(Map.new(facts))
      |> Snapshot.builder()

    snapshot
  end

  @doc "The money of an order, all that is owed or `minor`, as a provider told of it."
  @spec pay(World.t(), struct(), non_neg_integer() | nil) :: struct()
  def pay(world, %{id: id, currency: currency} = order, minor \\ nil) do
    {:ok, money} = Money.new(minor || order.total_minor, currency)
    amount = Pay.to_pay(money).amount
    now = DateTime.utc_now()

    payment =
      Ash.Seed.seed!(
        Payment,
        %{
          site_id: site_id(world),
          tenant: Tenant.name(site_id(world), :live),
          key_set: :live,
          provider: "stripe",
          provider_id: "pi_" <> Ash.UUIDv7.generate(),
          reference: id,
          order_id: id,
          needs: nil,
          status: :paid,
          amount: amount,
          amount_captured: amount,
          amount_refunded: Decimal.new(0),
          currency: currency,
          provider_created_at: now,
          synced_at: now,
          drive_at: nil
        },
        tenant: site_id(world)
      )

    {:ok, _order} = Counting.count(id, site_id(world))
    payment
  end

  @doc "The person of the world moves the order kept under `name` to the step `to`."
  @spec moves(World.t(), atom(), String.t()) :: World.t()
  def moves(world, name, to) do
    act(world, "moves #{name} to #{to}", fn world ->
      MishkaCommerce.move_order(thing(world, name), to, as(world))
    end)
  end

  @doc "The order as it is in the table now, with its lines."
  @spec now(World.t(), atom() | struct()) :: struct()
  def now(world, name) when is_atom(name), do: now(world, thing(world, name))

  def now(world, %{id: id}),
    do: MishkaCommerce.get_order!(id, [{:load, [:lines]} | system(world)])

  @doc "What happened to an order, the first thing first."
  @spec history(World.t(), atom()) :: [struct()]
  def history(world, name) do
    world
    |> thing(name)
    |> Map.fetch!(:id)
    |> MishkaCommerce.order_history!(system(world))
    |> Enum.reverse()
  end

  @doc "Asserts that the order stands at the step `key`."
  @spec assert_at(World.t(), atom(), String.t()) :: World.t()
  def assert_at(world, name, key) do
    assert now(world, name).step_key == key
    world
  end

  @doc "A step of the store by its key or by what people read."
  @spec step(World.t(), String.t()) :: struct() | nil
  def step(world, called),
    do: world |> site_id() |> Flow.all() |> Enum.find(&(called in [&1.key, &1.label]))

  defp system(world), do: [tenant: site_id(world), authorize?: false]
end
