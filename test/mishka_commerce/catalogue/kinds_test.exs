# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.KindsTest do
  use MishkaCommerce.Test.Case, async: true

  import ExUnit.CaptureLog
  import MishkaCommerce.Test.Catalogue

  alias MishkaCommerce.Catalogue.Kinds
  alias MishkaCommerce.Plugin.ProductKind.Sold
  alias MishkaCommerce.Test.Kinds.Voucher

  defmodule Broken do
    use MishkaCommerce.Plugin.ProductKind,
      key: "broken",
      label: "Broken",
      summary: "Raises whatever it is asked."

    @planted "planted-#{System.unique_integer([:positive])}"

    def planted, do: @planted

    @impl true
    def editor_section(_of), do: raise(@planted)
    @impl true
    def needs_delivery?(_sold), do: raise(@planted)
    @impl true
    def tracks_stock?(_sold), do: :perhaps
    @impl true
    def can_sell(_sold, _quantity), do: raise(@planted)
    @impl true
    def fulfil(_line, _buyer), do: {:error, "no"}
    @impl true
    def revoke(_line, _units, _why), do: :ok
    @impl true
    def restore(_line, _units), do: :ok
    @impl true
    def buyer_parts(_line, _buyer), do: []
    @impl true
    def line_state(_line), do: %{state: :failed, detail: nil}
    @impl true
    def erase(_buyer, _site_id), do: :ok
    @impl true
    def export(_buyer, _site_id), do: {:ok, []}
  end

  defp shop, do: world() |> store(:kiln) |> plug_in(Voucher) |> person(:owner)

  defp sold(world, name) do
    product = refresh(world, name) |> thing(name)
    Sold.of(product, variant(world, name), "A name")
  end

  test "goods with a parcel are the kind of every store, a plugin's is of the stores that have it on" do
    world = shop()
    assert Kinds.keys(site_id(world)) == ["physical", "voucher"]
    assert Kinds.keys(site_id(store(world, :tea))) == ["physical"]

    mug = world |> draft(:mug) |> sold(:mug)
    assert Kinds.needs_delivery?(mug) and Kinds.tracks_stock?(mug)
    assert Kinds.can_sell(mug, 5000) == :ok
  end

  test "a product keeps what its kind asks for, checked by the kind's own struct" do
    world = draft(shop(), :gift, kind: "voucher", kind_data: %{"valid_months" => 6})
    assert thing(world, :gift).kind_data == %{"valid_months" => 6, "most_at_once" => 10}

    voucher = sold(world, :gift)
    refute Kinds.needs_delivery?(voucher) or Kinds.tracks_stock?(voucher)
    assert Kinds.can_sell(voucher, 10) == :ok
    assert {:refuse, "That is more" <> _rest} = Kinds.can_sell(voucher, 11)

    world
    |> act("a wrong value", &save(&1, :gift, %{kind_data: %{"valid_months" => 0}}))
    |> assert_refused("not what this kind asks for")
    |> act("a mug again", &save(&1, :gift, %{kind: "physical"}), keep: :gift)
    |> assert_ok()
    |> then(&assert thing(&1, :gift).kind_data == %{})
  end

  test "with the plugin off its kind can't be chosen, set live or sold" do
    world = shop() |> draft(:gift, kind: "voucher") |> draft(:mug)
    voucher = sold(world, :gift)

    world
    |> switch("voucher", false)
    |> act("chooses it", &save(&1, :mug, %{kind: "voucher"}))
    |> assert_refused("not a kind of this store")
    |> act("sets it live", &MishkaCommerce.publish_product(thing(&1, :gift), as(&1)))
    |> assert_refused("needs a kind this store has on")
    |> act("renames it", &save(&1, :gift, %{type: "Gifts"}))
    |> assert_ok()

    assert {:refuse, _sentence} = Kinds.can_sell(voucher, 1)
  end

  test "a kind that fails sells nothing, and what it was given is not logged" do
    world = world() |> store(:kiln) |> plug_in(Broken) |> person(:owner)

    log =
      capture_log(fn ->
        world
        |> act("makes one", fn world ->
          facts = %{kind: "broken", content: %{texts: [words(world, "gift")]}}
          MishkaCommerce.create_product(facts, as(world))
        end)
        |> assert_refused("needs a kind this store has on")

        {:ok, sold} =
          Sold.builder(%{
            site_id: site_id(world),
            kind: "broken",
            product_id: "p",
            variant_id: "v",
            sku: "S"
          })

        assert {:refuse, "This can't be bought right now."} = Kinds.can_sell(sold, 1)
        refute Kinds.needs_delivery?(sold) or Kinds.tracks_stock?(sold)
      end)

    # Its own lines are there, and what it raised with is not. No other test raises with this value.
    for asked <- ["editor_section", "can_sell", "needs_delivery?"] do
      assert log =~ "KindsTest.Broken.#{asked} failed: RuntimeError"
    end

    refute log =~ Broken.planted()
  end
end
