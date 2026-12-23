# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.ItemTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Stock, only: [stocked: 3]
  import MishkaCommerce.Test.Storefront

  alias MishkaCommerce.Storefront
  alias MishkaCommerce.Storefront.Items

  @sizes [%{name: "Size", values: ["S", "L"]}]

  defp page(world, name, variant \\ nil) do
    visitor = visitor(world)

    text =
      thing(world, name)
      |> Ash.load!(:texts, tenant: site_id(world), authorize?: false)
      |> Map.fetch!(:texts)
      |> Enum.find(&(&1.language == visitor.language))

    {:ok, item, _product} = Items.page(visitor, text.slug, variant)
    item
  end

  defp card(world, name) do
    id = thing(world, name).id
    Enum.find(listing(world, "").items, &(&1.id == id))
  end

  test "a product with one variant can be put in the cart from its card" do
    world = world() |> store(:plain) |> live(:mug, count_stock: false)
    id = variant(world, :mug).id
    assert %{buy: %{variant_id: ^id, way: :add}, note: :in_stock} = card(world, :mug)
  end

  test "one with options is chosen on its page first" do
    world = world() |> store(:plain) |> shop_pages() |> live(:mug, options: @sizes)
    assert %{buy: %{variant_id: nil}} = card(world, :mug)

    large = variant(world, :mug, %{"Size" => "L"}).id
    item = page(world, :mug, large)
    assert item.buy.variant_id == large
    assert [%{name: "Size", chosen: "L", values: values}] = item.page.options
    assert Enum.map(values, &{&1.value, &1.chosen?}) == [{"S", false}, {"L", true}]
    assert Enum.all?(values, &(&1.href =~ "variant="))
  end

  test "a variant of another product, or none at all, is no choice" do
    world = world() |> store(:plain) |> live(:mug, options: @sizes) |> live(:bowl)
    first = page(world, :mug).buy

    for asked <- [variant(world, :bowl).id, "nothing", "", %{"a" => 1}, "'"] do
      assert page(world, :mug, asked).buy == first
    end
  end

  test "the stock is said in the words of Stock" do
    world =
      world() |> store(:plain) |> live(:mug, count_stock: true) |> live(:bowl, count_stock: true)

    world = stocked(world, :bowl, 30)

    assert %{note: :sold_out, stock: "Sold out", buy: %{way: :none}} = card(world, :mug)
    assert %{note: :in_stock, stock: "In stock", buy: %{way: :add}} = card(world, :bowl)
  end

  test "a set names what is in it" do
    world = world() |> store(:plain) |> shop_pages() |> live(:mug) |> live(:box, parts: [mug: 2])

    assert [%{quantity: 2, name: "" <> _name, href: "/shop/" <> _slug}] =
             page(world, :box).page.parts
  end

  test "the text of a seller is told as paragraphs, and none of it is markup" do
    text = "First <b>line</b>.\n\nSecond <script>alert(1)</script>."
    world = store(world(), :plain)
    words = Map.put(words(world, :mug), :description, text)

    paragraphs =
      world
      |> live(:mug, texts: [words])
      |> page(:mug)
      |> Map.fetch!(:page)
      |> Map.fetch!(:description)

    assert length(paragraphs) == 2
    assert Enum.all?(paragraphs, &is_binary/1)
  end

  test "a paused store shows its products and sells none" do
    world = world() |> store(:plain) |> live(:mug) |> person(:owner)
    assert Storefront.open?(site_id(world))
    MishkaCommerce.pause_store!(profile(world), as(world))
    world = person(world, :visitor)

    refute Storefront.open?(site_id(world))
    assert [%{items: [%{buy: %{way: :none}}]}] = Storefront.listing(site_id(world), %{})
    assert "The shop is taking a break" <> _more = Storefront.paused(site_id(world))
  end

  test "a site that is no store shows nothing and fails nowhere" do
    site = MishkaCmsCore.Test.Factory.create_site!().id

    assert Storefront.listing(site, %{}) == []
    assert Storefront.few(site, %{}, :newest, 4) == []
    assert Storefront.product(site, %{}, "mug") == []
    assert Storefront.currencies(site, %{}) == []
    assert Storefront.policies(site, %{}) == []
    assert %{price?: false} = Storefront.filters(site, %{})
  end
end
