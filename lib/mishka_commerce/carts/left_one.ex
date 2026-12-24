# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.LeftOne do
  @moduledoc """
  One left cart as the store sees it now: its lines at the prices of now with what is on the shelf, what stands in the way, and the first delivery at home
  as a buyer there would see it. It asks plugins about the prices, so it runs outside a transaction. How many queries it takes does not go by the lines.
  """

  alias MishkaCommerce.{Amount, Delivery, Stock}
  alias MishkaCommerce.Carts.{Cart, Goods, Who}
  alias MishkaCommerce.Storefront.Visitor

  @few 5

  @typedoc "How a line stands: `:gone` is not sold any more, `{:short, n}` has fewer than the cart holds."
  @type shelf :: :there | :gone | :refused | {:few, pos_integer()} | {:short, non_neg_integer()}

  @typedoc "A guess at why the buyer went away, the strongest first."
  @type why ::
          {:code, String.t()}
          | {:short, String.t()}
          | {:gone, String.t()}
          | {:delivery, Money.t()}
          | :payment
          | :looked

  @doc "The lines, what they come to, the delivery and why the buyer may have left. The lines of the cart are loaded."
  @spec of(Cart.t()) :: %{
          lines: [map()],
          items: Money.t() | nil,
          delivery: {:free | :costs, Money.t()} | nil,
          total: Money.t() | nil,
          why: [why()]
        }
  def of(%{site_id: site_id, lines: lines} = cart) do
    who = %Who{site_id: site_id, visitor: Visitor.of(site_id, cart.language)}
    goods = Goods.lines(lines, who, cart: cart.id)
    there = Enum.reject(goods, &Goods.gone?/1)
    ids = Enum.map(there, & &1.variant_id)
    free = Stock.free(ids, site_id)
    short = Stock.lacking(there, site_id, cart: cart.id)
    shown = Enum.map(goods, &Map.put(&1, :shelf, shelf(&1, free, short)))
    items = sum(Enum.map(there, & &1.total))
    delivery = if Enum.any?(there, & &1.delivered), do: delivery(site_id, items)

    %{
      lines: shown,
      items: items,
      delivery: delivery,
      total: total(items, delivery),
      why: why(cart, shown, items, delivery)
    }
  end

  defp shelf(%{unit: nil}, _free, _short), do: :gone

  defp shelf(%{variant_id: id, quantity: quantity, trouble: trouble}, free, short) do
    left = Map.get(free, id, 0)

    cond do
      id in short -> {:short, min(left, quantity - 1)}
      trouble != nil -> :refused
      left in quantity..@few//1 -> {:few, left}
      true -> :there
    end
  end

  defp sum([]), do: nil
  defp sum(amounts), do: Enum.reduce(amounts, &Money.add!/2)

  defp delivery(site_id, items) do
    with %{paused: false, rates: rates} = zone <- Delivery.home_zone(site_id),
         %{price: %Money{} = price} <- Enum.find(rates, & &1.offered) do
      free = Delivery.free_from(zone)
      reached? = free != nil and Amount.compare(items, free) != :lt
      if reached? or Money.zero?(price), do: {:free, Money.zero(price)}, else: {:costs, price}
    else
      _nothing_to_say -> nil
    end
  end

  defp total(items, {:costs, price}) when items != nil, do: Money.add!(items, price)
  defp total(items, _free_or_unknown), do: items

  defp why(cart, lines, items, delivery) do
    Enum.concat([
      if(cart.code not in [nil, ""] and is_nil(cart.code_id), do: [{:code, cart.code}], else: []),
      for(%{shelf: {:short, _left}, name: name} <- lines, do: {:short, name}),
      for(%{shelf: :gone, name: name} <- lines, do: {:gone, name}),
      saw(cart.stage, items, delivery),
      if(cart.stage == :payment, do: [:payment], else: []),
      if(cart.stage == :cart, do: [:looked], else: [])
    ])
  end

  defp saw(stage, _items, {:costs, price}) when stage in [:delivery, :payment],
    do: [{:delivery, price}]

  defp saw(_stage, _items, _delivery), do: []
end
