# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.OptionWordsTest do
  @moduledoc "What an option and its values are called in each language, while everything else names them by what they are."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Storefront

  alias MishkaCommerce.Catalogue.Helpers.OptionWords
  alias MishkaCommerce.Catalogue.Hooks.ProductTexts
  alias MishkaCommerce.Catalogue.OptionType
  alias MishkaCommerce.Orders.Bill
  alias MishkaCommerce.Storefront.{Filters, Items}

  @languages ["en", "es", "fa"]
  @spanish %{language: "es", name: " Talla ", values: %{"Large" => "Grande", "Gone" => "No"}}
  @sizes %{name: "Size", values: ["S", "Large"], texts: [@spanish]}

  defp shop(opts \\ []) do
    world = world() |> store(:tea, languages: @languages) |> shop_pages() |> person(:owner)
    english = words(world, :mug)
    spanish = %{language: "es", name: unique("Taza"), state: opts[:spanish] || :live}
    texts = [Map.put(english, :state, :live), spanish]
    live(world, :mug, texts: texts, options: [Map.merge(@sizes, opts[:option] || %{})])
  end

  defp option(world) do
    id = thing(world, :mug).id
    [option] = OptionType |> Ash.read!(tenant: site_id(world), authorize?: false)
    ^id = option.product_id
    option
  end

  defp saved(world, option) do
    facts = %{content: %{options: [option]}}
    mug = MishkaCommerce.get_product!(thing(world, :mug).id, as(world))
    MishkaCommerce.update_product(mug, facts, as(world))
  end

  defp shown(world, language) do
    visitor = visitor(world, language: language)
    [%{href: href}] = listing(world, "", language: language).items
    slug = href |> URI.parse() |> Map.fetch!(:path) |> Path.basename() |> URI.decode()
    {:ok, %{page: %{options: [option]}}, _product} = Items.page(visitor, slug, nil)
    {option.name, Enum.map(option.values, & &1.value)}
  end

  test "an option keeps its words, tidied, of the values it has" do
    assert %{texts: [%{"language" => "es", "name" => "Talla", "values" => values}]} =
             option(shop())

    assert values == %{"Large" => "Grande"}
  end

  test "a save that says nothing of them keeps them, and one of a renamed option too" do
    world = shop()
    {:ok, _mug} = saved(world, %{name: "Size", values: ["S", "Large", "XL"]})
    assert OptionWords.in_language(option(world), ["es", "en"]).values["Large"] == "Grande"

    {:ok, _mug} = saved(world, %{id: option(world).id, name: "Width", values: ["S", "Large"]})
    assert OptionWords.in_language(option(world), ["es", "en"]).name == "Talla"

    {:ok, _mug} = saved(world, %{name: "Width", values: ["S"], texts: []})
    assert option(world).texts == []
  end

  test "a language of no site, one twice and a word that is too long are refused" do
    world = shop()

    for {texts, said} <- [
          {[%{language: "de", name: "Größe"}], "another one of this site"},
          {[%{language: "en", name: "Size"}], "another one of this site"},
          {[@spanish, %{language: "es", name: "Tamaño"}], "twice"},
          {[%{language: "es", values: %{"Large" => String.duplicate("a", 41)}}], "letters"}
        ] do
      assert {:error, error} = saved(world, Map.put(@sizes, :texts, texts))
      assert Exception.message(error) =~ said
    end
  end

  test "a buyer reads them on the page, each from the first language that has it" do
    world = shop()
    assert shown(world, "en") == {"Size", ["S", "Large"]}
    assert shown(world, "es") == {"Talla", ["S", "Grande"]}
    assert shown(world, "fa") == {"Size", ["S", "Large"]}
  end

  test "a page that is shown in another language says its options in that one" do
    assert shown(shop(spanish: :draft), "es") == {"Size", ["S", "Large"]}
  end

  test "a filter reads in the language of the visitor and asks by what the option is" do
    world = shop()

    assert Filters.of(visitor(world, language: "es")) == [
             %{
               name: "Size",
               label: "Talla",
               values: [%{value: "S", label: "S"}, %{value: "Large", label: "Grande"}]
             }
           ]

    assert sees(world, "option[Size][]=Large", language: "es") == [:mug]
    assert sees(world, "option[Talla][]=Grande", language: "es") == [:mug]
    assert %{asked: %{options: none}} = listing(world, "option[Talla][]=Grande", language: "es")
    assert none == %{}
  end

  test "a variant is called in the language that is asked, and an order by its identity" do
    world = shop()
    %{id: id} = variant(world, :mug, %{"Size" => "Large"})

    label = fn language ->
      Ash.load!(
        variant(world, :mug, %{"Size" => "Large"}),
        [options_label: %{language: language}],
        tenant: site_id(world),
        authorize?: false
      ).options_label
    end

    assert Enum.map(@languages, label) == ["Large", "Grande", "Large"]

    assert {:ok, [%{variant_name: "Large", option_values: %{"Size" => "Large"}}]} =
             Bill.lines([%{variant_id: id, quantity: 1}], site_id(world))
  end

  test "what has no word is missing from a language, but not a number or a short size" do
    world = shop(option: %{values: ["S", "250 ml", "Large"]})
    id = site_id(world)

    assert %{"en" => {1, 1}, "es" => {1, 1}, "fa" => {0, 1}} =
             ProductTexts.counts(id, @languages)

    {:ok, _mug} = saved(world, Map.merge(@sizes, %{values: ["Large", "Small"]}))
    assert %{"en" => {1, 1}, "es" => {0, 1}} = ProductTexts.counts(id, ["en", "es"])
    assert [%{what: "Options", state: :partly}] = ProductTexts.missing(id, "es", 5)
    assert [%{what: "Name and Options", state: :not_started}] = ProductTexts.missing(id, "fa", 5)

    for {value, needs?} <- [{"XL", false}, {"250 ml", false}, {"Oat", true}, {"白", true}] do
      assert OptionWords.needs_word?(value) == needs?, value
    end
  end

  test "a copy of a product has them too" do
    world = shop()
    copy = MishkaCommerce.duplicate_product!(thing(world, :mug).id, %{}, as(world))
    [option] = Ash.load!(copy, :options, as(world)).options
    assert OptionWords.in_language(option, ["es", "en"]).name == "Talla"
  end
end
