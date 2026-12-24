# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.PlansTest do
  @moduledoc """
  The reads of money go through their index, asked of PostgreSQL itself. A few rows are read whole whatever index there is, so a
  test forbids that, and what is left says whether an index can serve the query at all.
  """

  use MishkaCommerce.Test.Case, async: true

  import Ash.Expr
  import Ecto.Query, only: [from: 2]
  import MishkaCommerce.Test.Shop, only: [shop: 0]

  require Ash.Query

  alias Ecto.Adapters.SQL
  alias MishkaCommerce.Numbers.{DayTotal, HourTotal}
  alias MishkaCommerce.Numbers.Helpers.Scope
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Repo

  setup do
    %{world: shop()}
  end

  defp plan(%Ecto.Query{} = query) do
    {sql, values} = SQL.to_sql(:all, Repo, query)

    {:ok, plan} =
      Repo.transaction(fn ->
        Repo.query!("SET LOCAL enable_seqscan = off")
        Repo.query!("EXPLAIN " <> sql, values).rows
      end)

    plan |> List.flatten() |> Enum.join("\n")
  end

  test "the days and the hours of a store are read by the day", %{world: world} do
    for resource <- [DayTotal, HourTotal] do
      since = expr(day >= ^Date.add(Date.utc_today(), -30))

      rows = Scope.query(resource, person(world), since)
      plan = plan(from(row in rows, select: row.id))
      assert plan =~ ~r/Index.*(day_total|hour_total)/
      assert plan =~ ~r/Index Cond: .*day/
    end
  end

  test "the orders nobody paid in time are read through the index of those with no money",
       _context do
    {:ok, query} =
      Order
      |> Ash.Query.filter(overdue)
      |> Ash.Query.data_layer_query()

    assert plan(query) =~ "mishka_commerce_orders_overdue_index"
  end
end
