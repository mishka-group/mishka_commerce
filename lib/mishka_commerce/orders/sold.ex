# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Sold do
  @moduledoc """
  What one buyer bought, and what of one product was sold, for the cards on their pages. Test orders and cancelled ones do not count, and
  what went back to a buyer is not spent. An amount is of the orders in the currency asked for.

  `orders` counts every order that is left. `spent` is what the store has of their money, and an order counts in the `average` from the
  moment the store has some of it: one that waits, failed, is paid at the door later or went back whole makes no order of theirs cheaper.
  """

  import Ash.Expr

  require Ash.Query

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Orders.{Order, OrderLine}

  @type to_buyer :: %{
          orders: non_neg_integer(),
          spent: Money.t(),
          average: Money.t() | nil,
          last_at: DateTime.t() | nil
        }
  @type of_product :: %{orders: non_neg_integer(), units: non_neg_integer(), sales: Money.t()}

  @doc "How often a customer of the store ordered, what they spent, what an order of theirs costs usually, and when the last was."
  @spec to_buyer(String.t(), String.t(), String.t()) :: to_buyer()
  def to_buyer(customer_id, currency, site_id) do
    counted =
      Order
      |> Ash.Query.filter(customer_id == ^customer_id and not test and state != :ended)
      |> Ash.aggregate!(
        [
          {:orders, :count},
          {:bought, :count, query: [filter: expr(total[:currency] == ^currency and worth > 0)]},
          {:spent, :sum, field: :worth, query: [filter: expr(total[:currency] == ^currency)]},
          {:last_at, :max, field: :placed_at}
        ],
        tenant: site_id,
        authorize?: false
      )

    spent = money(counted.spent, currency)

    %{
      orders: counted.orders,
      spent: spent,
      average: if(counted.bought > 0, do: spent |> Money.div!(counted.bought) |> Amount.round()),
      last_at: counted.last_at
    }
  end

  @doc "In how many orders a product of the store is, how many units of it were sold and for how much, since `from`."
  @spec of_product(String.t(), String.t(), String.t(), DateTime.t()) :: of_product()
  def of_product(product_id, currency, site_id, from) do
    counted =
      OrderLine
      |> Ash.Query.filter(product_id == ^product_id and placed_at >= ^from)
      |> Ash.Query.filter(not order.test and order.state != :ended)
      |> Ash.aggregate!(
        [
          {:orders, :count, field: :order_id, uniq?: true},
          {:units, :sum, field: :quantity},
          {:sales, :sum, field: :worth, query: [filter: expr(total[:currency] == ^currency)]}
        ],
        tenant: site_id,
        authorize?: false
      )

    %{
      orders: counted.orders,
      units: counted.units || 0,
      sales: money(counted.sales, currency)
    }
  end

  defp money(sum, currency), do: Amount.of(currency, sum || 0)
end
