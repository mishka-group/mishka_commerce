# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.SnapshotTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Carts.Snapshot

  @two %{reference: "mug", name: "Mug", quantity: 2, unit_minor: 2500, total_minor: 4500}
  @asked %{
    currency: "USD",
    lines: [Map.put(@two, :discount_minor, 500)],
    items_minor: 5000,
    discount_minor: 500,
    delivery_minor: 700,
    tax_minor: 400,
    credit_minor: 100,
    total_minor: 5500
  }

  defp wrong(changes) do
    {:error, errors} = @asked |> Map.merge(changes) |> Snapshot.builder()
    Enum.map(errors, & &1.field)
  end

  test "it is stored as plain data and read back the same" do
    more = %{
      email: " ada@shop.test ",
      ship_to: %{name: "Ada", country: "de"},
      delivery: %{key: "post", name: "Post"},
      custom: %{"gift" => %{"words" => "Hello"}}
    }

    assert {:ok, snapshot} = @asked |> Map.merge(more) |> Snapshot.builder()
    assert %{email: "ada@shop.test", ship_to: %{country: "DE"}} = snapshot
    stored = snapshot |> Snapshot.dump() |> JSON.encode!() |> JSON.decode!()
    assert Snapshot.of(%{snapshot: stored}) == snapshot
    assert %{minor: 5500, currency: "USD"} = Snapshot.total(snapshot)
    assert Snapshot.of(%{snapshot: %{}}) == nil
  end

  test "tax that is in the prices is not added" do
    assert {:ok, _snapshot} =
             Snapshot.builder(%{@asked | total_minor: 5100} |> Map.put(:tax_included, true))
  end

  test "amounts that do not add up are refused, each by its name" do
    assert wrong(%{total_minor: 5501}) == [:total_minor]
    assert wrong(%{items_minor: 5001}) == [:items_minor]
    assert wrong(%{discount_minor: 0, total_minor: 6000}) == [:discount_minor]
    assert wrong(%{lines: [@two]}) == [:lines]
    assert wrong(%{lines: []}) == [:lines]
    assert wrong(%{tax_minor: -400, total_minor: 4700}) == [:tax_minor]
  end

  test "what the shape does not know is refused" do
    assert :colour in wrong(%{colour: "red"})
  end
end
