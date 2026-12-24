# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.SnapshotTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Money, as: Old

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
    total_minor: 5500,
    ship_to: %{country: "US"},
    delivery: %{key: "rate:1", name: "Post"},
    discounts: %{
      currency: "USD",
      items: Old.at(5000, "USD"),
      off: Old.at(500, "USD"),
      delivery_off: Old.at(0, "USD"),
      total: Old.at(4500, "USD"),
      plain: nil,
      parts: [
        %{
          discount_id: "one",
          name: "Spring",
          kind: "amount",
          amount: Old.at(500, "USD"),
          delivery: Old.at(0, "USD")
        }
      ]
    }
  }

  defp off(minor, delivery \\ 0) do
    part = %{
      discount_id: "one",
      name: "Spring",
      kind: "amount",
      amount: Old.at(minor, "USD"),
      delivery: Old.at(delivery, "USD")
    }

    %{
      currency: "USD",
      items: Old.at(5000, "USD"),
      off: Old.at(minor, "USD"),
      delivery_off: Old.at(delivery, "USD"),
      total: Old.at(5000 - minor, "USD"),
      parts: [part]
    }
  end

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
    assert Money.equal?(Snapshot.total(snapshot), Money.new(:USD, 55))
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

  describe "a discount" do
    test "that no rule gave is refused, and so is one that says another amount" do
      line = %{@two | quantity: 1, unit_minor: 5000, total_minor: 100}

      off = %{
        lines: [Map.put(line, :discount_minor, 4900)],
        discount_minor: 4900,
        total_minor: 1100
      }

      assert wrong(Map.put(off, :discounts, nil)) == [:discounts]
      assert wrong(off) == [:discounts]

      assert {:ok, _all_said} =
               @asked |> Map.merge(off) |> Map.put(:discounts, off(4900)) |> Snapshot.builder()
    end

    test "is one of its parts, of this cart and in its currency" do
      assert wrong(%{discounts: %{off(500) | parts: []}}) == [:discounts]
      assert wrong(%{discounts: %{off(500) | items: Old.at(9000, "USD")}}) == [:discounts]
      assert wrong(%{discounts: %{off(500) | currency: "EUR"}}) == [:discounts]
    end

    test "off the delivery is said too" do
      post = %{key: "rate:1", name: "Post", price_minor: 1000}
      assert wrong(%{delivery: post}) == [:discounts]
      assert wrong(%{delivery: post, discounts: off(500, 200)}) == [:discounts]

      assert {:ok, _said} =
               @asked
               |> Map.merge(%{delivery: post, discounts: off(500, 300)})
               |> Snapshot.builder()
    end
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
    end

    test "is needed by whatever has to be sent, and by nothing else" do
      assert refused?(nil, @home)
      file = Map.merge(@two, %{discount_minor: 500, delivered: false})
      mug = %{file | reference: "real", delivered: true}
      nothing = %{delivery: nil, ship_to: nil, delivery_minor: 0, total_minor: 4800}

      assert {:ok, %{delivery: nil}} =
               @asked |> Map.merge(nothing) |> Map.put(:lines, [file]) |> Snapshot.builder()

      assert wrong(%{nothing | delivery_minor: 700, total_minor: 5500} |> Map.put(:lines, [file])) ==
               [:delivery]

      both = %{lines: [file, mug], items_minor: 10_000, discount_minor: 1000, total_minor: 9300}
      assert wrong(Map.merge(nothing, both)) == [:delivery]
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
