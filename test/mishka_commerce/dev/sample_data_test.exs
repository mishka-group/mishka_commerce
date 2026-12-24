# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Dev.SampleDataTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Dev.Samples

  test "three stores, one of them right to left, each in a currency of its own" do
    stores = Samples.stores()
    assert Enum.map(stores, & &1.key) == ["kiln", "matcha", "dar"]
    assert Enum.map(stores, & &1.currency) == ["USD", "JPY", "AED"]
    assert Enum.any?(stores, &(hd(&1.languages) == "ar"))
  end

  test "every store has every topic, and what its rows name is there" do
    assert length(Samples.topics()) == 15

    for %{key: key, languages: [own | _]} <- Samples.stores() do
      for topic <- Samples.topics(), do: refute(Samples.rows(key, topic) == [])

      products = Samples.rows(key, "products")
      orders = Samples.rows(key, "orders")
      emails = MapSet.new(Samples.rows(key, "customers"), & &1["email"])
      numbers = MapSet.new(orders, & &1["number"])

      assert Enum.all?(products, &is_binary(&1["texts"][own]["name"]))
      assert Enum.all?(orders, &(&1["buyer"] == nil or &1["buyer"] in emails))
      assert Enum.all?(Samples.rows(key, "returns"), &(&1["order"] in numbers))

      for %{"lines" => lines, "items" => items} <- orders do
        costs = Enum.map(lines, &Decimal.new(&1["total"]))
        assert Decimal.eq?(Enum.reduce(costs, &Decimal.add/2), Decimal.new(items))
      end
    end
  end

  test "no buyer has an address that could be somebody's" do
    for %{key: key} <- Samples.stores(), %{"email" => email} <- Samples.rows(key, "customers") do
      assert email =~ ~r/@([a-z0-9-]+\.example|example\.com)$/
    end
  end
end
