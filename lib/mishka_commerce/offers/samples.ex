# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Samples do
  @moduledoc """
  The discounts of a sample store (`MishkaCommerce.Dev.Samples`), each made through its own action as the store's owner and
  then given the days the design says. A discount is known again by its name.

  Their uses come with the sample orders, since a use is always an order's.
  """

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Dev.{Sample, Samples}
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Offers.Discount

  @same [
    "name",
    "code",
    "kind",
    "percent",
    "first_order_only",
    "once_per_customer"
  ]

  @doc "Makes the discounts the store has not yet."
  @spec run(Sample.t()) :: Samples.filled()
  def run(%Sample{} = sample),
    do: Samples.fill(sample, "offers.discounts", Discount, {"name", :name}, &make(&1, sample))

  defp make(row, %{site_id: site_id, actor: actor, store: %{currency: currency}}) do
    opts = [tenant: site_id, actor: actor]

    facts =
      row
      |> Map.take(@same)
      |> Map.merge(%{
        "amount" => row["amount"] && Amount.of(currency, row["amount"]),
        "cart_from" => Amount.of(currency, row["cart_from"]),
        "limit_total" => row["limit"],
        "automatic" => is_nil(row["code"]),
        "start" => if(row["state"] == "draft", do: :draft, else: :now)
      })

    facts |> MishkaCommerce.create_discount!(opts) |> dated(row, opts)
  end

  defp dated(discount, %{"state" => "draft"}, _opts), do: discount

  defp dated(discount, row, opts) do
    today = TimeZones.today(discount.site_id)
    day = fn days -> days && Date.add(today, -days) end

    MishkaCommerce.update_discount!(
      discount,
      %{starts_on: day.(row["starts_days_ago"]), ends_on: day.(row["ends_days_ago"])},
      opts
    )
  end
end
