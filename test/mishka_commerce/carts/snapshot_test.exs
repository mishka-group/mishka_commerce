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
    customer_id: "0190a0a0-0000-7000-8000-000000000001",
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
      delivery: %{key: "rate:post", name: "Post"},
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

  test "store credit names whose it is" do
    assert {:error, errors} = @asked |> Map.delete(:customer_id) |> Snapshot.builder()
    assert [:customer_id] = Enum.map(errors, & &1.field)
  end

  test "what the shape does not know is refused" do
    assert :colour in wrong(%{colour: "red"})
  end

  describe "a delivery" do
    @home %{country: "US", postcode: "97214", line1: "418 SE Alder St"}
    @post %{key: "rate:1", name: "Post"}
    @van %{key: "local", name: "Our van"}

    defp sent(delivery, place),
      do: @asked |> Map.merge(%{delivery: delivery, ship_to: place}) |> Snapshot.builder()

    defp refused?(delivery, place) do
      case sent(delivery, place) do
        {:error, errors} -> Enum.any?(errors, &(&1.field == :delivery))
        {:ok, _snapshot} -> false
      end
    end

    test "that is settled for its address is kept" do
      for key <- ["rate:1", "carrier:dhl:express", "pickup:1", "local"],
          do: assert({:ok, _snapshot} = sent(%{key: key, name: "Way"}, @home))

      assert {:ok, _snapshot} = sent(%{key: "pickup:1", name: "The shop"}, nil)
      assert {:ok, %{delivery: nil}} = sent(nil, nil)
    end

    test "that still depends on something, or is an estimate, is refused with a whole address too" do
      for way <- [@post, @van],
          unknown <- ["postcode", :postcode, "distance", :distance, ""],
          do: assert(refused?(Map.put(way, :depends_on, unknown), @home))

      for way <- [@post, @van, %{key: "pickup:1", name: "The shop"}],
          do: assert(refused?(Map.put(way, :estimate, true), @home))
    end

    test "that is sent needs its address" do
      for key <- ["rate:1", "carrier:dhl:express", "local"],
          do: assert(refused?(%{key: key, name: "Way"}, nil))
    end

    test "of the store's own needs a postcode or a street, never a country alone" do
      assert {:ok, _snapshot} = sent(@van, Map.delete(@home, :postcode))
      assert {:ok, _snapshot} = sent(@van, Map.delete(@home, :line1))
      assert refused?(@van, %{country: "US"})
      assert refused?(@van, %{country: "US", postcode: " "})
    end

    test "keeps whether it needs a label and till when its price holds, as they were said" do
      more = %{needs_label: false, valid_until: "2026-12-24T10:00:00Z"}
      way = Map.merge(%{key: "carrier:lockers:small", name: "Locker"}, more)
      assert {:ok, snapshot} = sent(way, @home)
      stored = snapshot |> Snapshot.dump() |> JSON.encode!() |> JSON.decode!()
      assert Snapshot.of(%{snapshot: stored}) == snapshot
      assert Map.take(snapshot.delivery, [:needs_label, :valid_until]) == more
      assert {:ok, %{delivery: %{needs_label: nil}}} = sent(@post, @home)
    end

    test "nobody knows is refused" do
      for key <- ["post", "drone:1", "rate", "rate:", "pickup", "pickup:", "local:1", "Rate:1"],
          do: assert(refused?(%{key: key, name: "Way"}, @home), key)

      assert refused?(%{key: "pickup:1", name: "Way", kind: "rate"}, @home)
    end
  end
end
