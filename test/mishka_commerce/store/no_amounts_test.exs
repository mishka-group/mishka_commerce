# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.NoAmountsTest do
  use MishkaCommerce.Test.Case, async: true

  alias Ash.Resource.Info
  alias MishkaCommerce.Repo
  alias MishkaCommerce.Store.StoreProfile
  alias MishkaCommerce.Store.Validations.NoAmounts

  test "every column of the database that keeps an amount is looked at" do
    held =
      Repo.query!("""
      SELECT c.table_name, c.column_name FROM information_schema.columns c
      JOIN information_schema.tables t USING (table_schema, table_name)
      WHERE t.table_type = 'BASE TABLE' AND c.table_schema = 'public'
        AND c.table_name LIKE 'mishka_commerce_%'
        AND (c.udt_name IN ('money_with_currency', '_money_with_currency') OR c.column_name LIKE '%\\_minor')
      """).rows
      |> MapSet.new(fn [table, column] -> {table, column} end)

    looked_at =
      for {resource, names} <- NoAmounts.columns(), name <- names, into: MapSet.new() do
        {AshPostgres.DataLayer.Info.table(resource),
         to_string(Info.attribute(resource, name).source)}
      end

    left_out = MapSet.difference(held, looked_at)
    own = AshPostgres.DataLayer.Info.table(StoreProfile)

    assert MapSet.size(looked_at) > 0
    assert Enum.reject(left_out, fn {table, _column} -> table == own end) == []
  end

  test "resources with no amount among them raise, and are never taken for a store with none" do
    assert_raise ArgumentError, ~r/no resource keeps an amount/, fn ->
      NoAmounts.columns([MishkaCommerce.Stock.Location])
    end
  end
end
