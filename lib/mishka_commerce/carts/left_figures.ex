# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.LeftFigures do
  @moduledoc """
  The numbers about left carts, read as the person who looks: of one store, or of every store for a master, with the money in US dollars then.

      LeftFigures.of(user)
      #=> %{open: 4, worth: Money.new(:USD, "212.00"), left: 31, started: 90, reminded: 9, won: 3, sales: …, stages: %{cart: 12, …}, waiting: 2}

  One query for each store, however many carts it has. A store with no rate to US dollars counts with its carts and not with its money.
  """

  require Ash.Query

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Carts.Cart
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Store.Helpers.Rates
  alias MishkaCommerce.Store.StoreProfile

  @days 30
  @stages [:cart, :contact, :delivery, :payment]
  @counts [:open, :waiting, :left, :reminded, :won] ++ @stages

  @doc "The numbers of the last #{@days} days, and what is open now."
  @spec of(map()) :: map()
  def of(actor) do
    currency = currency(actor)
    each = actor |> stores() |> Enum.map(&store(&1, actor, currency))
    counts = Map.new(@counts, fn name -> {name, Enum.sum_by(each, & &1[name])} end)

    Map.merge(counts, %{
      worth: sum(each, :worth, currency),
      sales: sum(each, :sales, currency),
      stages: Map.take(counts, @stages),
      orders: Enum.sum_by(each, & &1.orders),
      stores: length(each)
    })
  end

  defp currency(%{site_id: nil}), do: "USD"

  defp currency(%{site_id: site_id}),
    do: MishkaCommerce.public_store_profile!(tenant: site_id, authorize?: false).currency

  defp stores(%{site_id: nil} = master) do
    StoreProfile
    |> Ash.Query.for_read(:master_read, %{}, Reader.opts(master))
    |> Ash.read!()
  end

  defp stores(%{site_id: site_id}),
    do: [MishkaCommerce.public_store_profile!(tenant: site_id, authorize?: false)]

  defp store(%{site_id: site_id, currency: own}, actor, currency) do
    carts = Cart |> read(actor) |> Ash.Query.filter(site_id == ^site_id)
    recent = Ash.Query.filter(Cart, left_at >= ago(@days, :day))
    open = Ash.Query.filter(Cart, listed? and is_nil(won_at))
    won = Ash.Query.filter(Cart, won_at >= ago(@days, :day))

    asked =
      [
        {:open, :count, query: open},
        {:worth, :sum, field: :goods_worth, query: in_currency(open, own)},
        {:waiting, :count, query: Ash.Query.filter(open, standing == :open)},
        {:left, :count, query: recent},
        {:reminded, :count, query: Ash.Query.filter(recent, reminded?)},
        {:won, :count, query: won}
      ] ++
        for stage <- @stages,
            do: {stage, :count, query: Ash.Query.filter(recent, stage == ^stage)}

    found = Ash.aggregate!(carts, asked)
    orders = Order |> read(actor) |> Ash.Query.filter(site_id == ^site_id)
    recent_orders = Ash.Query.filter(orders, placed_at >= ago(@days, :day) and not test)

    won_ids =
      carts
      |> Ash.Query.filter(won_at >= ago(@days, :day))
      |> Ash.Query.select([:won_order_id])
      |> Ash.read!()
      |> Enum.map(& &1.won_order_id)

    sales =
      orders
      |> Ash.Query.filter(id in ^won_ids and currency == ^own)
      |> Ash.sum!(:total)

    Map.merge(found, %{
      orders: Ash.count!(recent_orders),
      worth: shown(found.worth, own, currency, site_id),
      sales: shown(sales, own, currency, site_id)
    })
  end

  defp in_currency(query, own), do: Ash.Query.filter(query, goods_worth[:currency] == ^own)

  defp read(resource, actor) do
    action = Reader.action(actor.site_id, :read, :master_read)
    Ash.Query.for_read(resource, action, %{}, Reader.opts(actor))
  end

  defp shown(nil, _own, currency, _site_id), do: Amount.of(currency, 0)
  defp shown(money, same, same, _site_id), do: money

  defp shown(money, _own, currency, site_id) do
    with %{} = rates <- Rates.of(site_id),
         {:ok, money} <- Rates.convert(rates, money, currency) do
      money
    else
      _no_rate -> Amount.of(currency, 0)
    end
  end

  defp sum(each, name, currency),
    do: Enum.reduce(each, Amount.of(currency, 0), &Money.add!(&1[name], &2))
end
