# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Shop do
  @moduledoc """
  A shop that sells one mug, for the tests about money over time: what the buyer presses, pays and gets. The provider
  is `MishkaCommerce.Test.Provider` and the orders are `MishkaCommerce.Test.Orders`.
  """

  import Ecto.Query, only: [from: 2]
  import MishkaCommerce.Test.Pay, only: [bought: 1, payments: 1]
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.{Money, Pay}
  alias MishkaCommerce.Pay.{Checkout, Payment}
  alias MishkaCommerce.Test.{Orders, Provider}

  def usd(minor), do: Money.new(minor, "USD") |> elem(1)

  def shop(world \\ world(), key \\ :kiln, opts \\ []) do
    world
    |> store(key)
    |> MishkaCommerce.Test.Pay.connected("stripe", mode: opts[:mode] || :live)
    |> switch("provider_tax", false)
    |> person(:owner)
  end

  @doc "The orders of the store: each costs what its cart did."
  def orders(world), do: Orders.open(world, &Snapshot.total/1)

  def press(world, more \\ %{}) do
    costs = Map.get(more, :costs, 5000)

    asked = %{
      way: "stripe:card",
      cart_id: Ecto.UUID.generate(),
      cart_version: "v1",
      snapshot: bought(costs),
      attempt: 1,
      total: usd(costs),
      tax: nil,
      success_url: "https://shop.test/a",
      cancel_url: "https://shop.test/b"
    }

    Pay.checkout(site_id(world), Map.merge(asked, Map.delete(more, :costs)))
  end

  def opened(world, more \\ %{}) do
    {:ok, %{checkout: checkout}} = press(world, more)
    checkout
  end

  def rest(world, order, way \\ "stripe:card") do
    Pay.checkout_order(site_id(world), order, %{
      way: way,
      success_url: "https://shop.test/a",
      cancel_url: "https://shop.test/b"
    })
  end

  def paid(world, provider, checkout, more \\ %{}) do
    id = Provider.pay(provider, checkout.checkout_id, more)
    Provider.tell(world, provider, id)
    row(world, id)
  end

  def row(world, id), do: Enum.find(payments(world), &(&1.provider_id == id))

  @doc "What the provider says now, with nobody hearing of it: the row is written, and what listens died."
  def silently(world, id, changes) do
    MishkaCommerce.Repo.update_all(
      from(p in "mishka_commerce_payments", where: p.provider_id == ^id),
      set: [drive_at: DateTime.utc_now()] ++ changes
    )

    row(world, id)
  end

  @doc "The job comes to every payment that waits for it, however long it was to wait."
  def drives(world) do
    for %{drive_at: %DateTime{}} = payment <- payments(world), do: drive(payment)
    world
  end

  def drive(%Payment{} = payment),
    do: Ash.update!(payment, %{}, action: :drive, authorize?: false)

  @doc "Gives a payment back as `opts` say, has the job send it, and answers its row."
  def sent_back(world, %Payment{} = payment, opts) do
    with {:ok, _decided} <- Pay.give_back(payment, opts) do
      world |> row(payment.provider_id) |> drive()
      {:ok, row(world, payment.provider_id)}
    end
  end

  @doc "The payments `Needs you` shows once the two minutes of a new one are over."
  def needs_you(world) do
    long_ago = DateTime.add(DateTime.utc_now(), -3, :minute)

    MishkaCommerce.Repo.update_all(
      from(p in "mishka_commerce_payments",
        where: p.site_id == type(^site_id(world), Ecto.UUID),
        where: p.needs == "no_order"
      ),
      set: [needs_since: long_ago]
    )

    MishkaCommerce.payments_that_need_you!(tenant: site_id(world), authorize?: false)
  end

  def attempts(world) do
    Checkout |> Ash.read!(tenant: site_id(world), authorize?: false) |> Enum.sort_by(& &1.id)
  end
end
