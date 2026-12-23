# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.ToReadTest do
  @moduledoc "What a buyer reads in a language that is not wholly written: the first text there is, and never nothing."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue

  alias MishkaCommerce.Catalogue.Helpers.CollectionWords
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerce.Test

  @languages ["en", "fr", "fr-CA", "pt-BR", "pt-AO", "de"]

  defp shop(languages \\ @languages),
    do: world() |> store(:atelier, languages: languages) |> person(:owner)

  defp said(world, name, texts) do
    world =
      act(world, "writes", &save(&1, name, %{content: %{texts: texts}}), keep: name)
      |> assert_ok()

    for %{language: language} <- tl(texts), reduce: world do
      world ->
        world
        |> act(
          "shows #{language}",
          fn world ->
            MishkaCommerce.set_product_language(thing(world, name), language, :live, as(world))
          end,
          keep: name
        )
        |> assert_ok()
    end
  end

  defp at(world, language, slug) do
    opts = [tenant: site_id(world), not_found_error?: false]
    text = MishkaCommerce.public_product_text!(language, slug, opts)
    text && {text.language, text.slug}
  end

  defp moved(world, language, slug) do
    opts = [tenant: site_id(world), not_found_error?: false]
    text = MishkaCommerce.former_product_text!(language, slug, opts)
    text && {text.language, text.slug}
  end

  test "the languages to read: the reader's, those it falls back to, the main one, then any other" do
    id = site_id(shop())
    assert ShopLanguages.to_read(id, "fr-CA") == ["fr-CA", "fr", "en", "pt-BR", "pt-AO", "de"]
    assert ["pt-AO", "pt-BR", "en" | _others] = ShopLanguages.to_read(id, "pt-AO")
    assert ["en", "fr" | _others] = ShopLanguages.to_read(id, "en")
    assert ["en" | _others] = ShopLanguages.to_read(id, "xx")
  end

  test "one the shop does not show is read last, so its words stand in only where there are no others" do
    world = shop()
    Test.put!(store(world), "commerce.languages.hidden", ["fr-CA"])
    id = site_id(world)
    assert ShopLanguages.to_read(id, "fr-CA") == ["fr", "en", "pt-BR", "pt-AO", "de", "fr-CA"]
  end

  test "a collection is called what its reader's nearest language calls it" do
    world =
      collection(shop(), :gifts,
        name: "Gifts",
        note: "For all",
        texts: [%{language: "fr", name: "Cadeaux"}, %{language: "de", name: "Geschenke"}]
      )

    words = &CollectionWords.in_language(thing(world, :gifts), &1)
    assert words.("fr-CA") == %{name: "Cadeaux", note: "For all"}
    assert words.("de") == %{name: "Geschenke", note: "For all"}
    assert words.("pt-AO") == %{name: "Gifts", note: "For all"}
    assert words.("en") == %{name: "Gifts", note: "For all"}
  end

  test "a product answers in every language, at the address of the words it is read in" do
    world =
      shop()
      |> live(:mug, texts: [%{language: "en", name: "Mug", slug: "mug"}])
      |> live(:cup, texts: [%{language: "en", name: "Cup", slug: "cup"}])
      |> said(:mug, [
        %{language: "en", name: "Mug", slug: "mug"},
        %{language: "fr", name: "Tasse", slug: "tasse"}
      ])

    assert at(world, "fr-CA", "tasse") == {"fr", "tasse"}
    assert at(world, "fr", "tasse") == {"fr", "tasse"}
    assert at(world, "de", "mug") == {"en", "mug"}
    assert at(world, "fr-CA", "cup") == {"en", "cup"}
    assert at(world, "fr-CA", "mug") == nil
    assert at(world, "en", "tasse") == nil
    assert at(world, "en", "nothing") == nil

    assert moved(world, "fr-CA", "mug") == {"fr", "tasse"}
    assert moved(world, "en", "tasse") == {"en", "mug"}
    assert moved(world, "en", "nothing") == nil
  end

  test "words that are not live yet are read by nobody" do
    world =
      shop()
      |> live(:mug, texts: [%{language: "en", name: "Mug", slug: "mug"}])
      |> act("writes", fn world ->
        texts = [
          %{language: "en", name: "Mug", slug: "mug"},
          %{language: "fr", name: "Tasse", slug: "tasse"}
        ]

        save(world, :mug, %{content: %{texts: texts}})
      end)
      |> assert_ok()

    assert at(world, "fr", "mug") == {"en", "mug"}
    assert at(world, "fr", "tasse") == nil
  end

  test "a product with nothing in the main language is named by what it has, in a list and its order" do
    world =
      shop(["en", "fr"])
      |> live(:mug, texts: [%{language: "en", name: "Beaker", slug: "beaker"}])
      |> live(:cup, texts: [%{language: "en", name: "Cup", slug: "cup"}])
      |> speaks(["fr", "en"])

    names =
      [load: [name_in: %{language: "fr"}], query: [sort: [name_in: {%{language: "fr"}, :asc}]]]
      |> Keyword.merge(as(world))
      |> MishkaCommerce.list_products!()
      |> Enum.map(& &1.name_in)

    assert names == ["Beaker", "Cup"]
    assert at(world, "fr", "beaker") == {"en", "beaker"}

    [variant] =
      MishkaCommerce.list_variants!([load: [name_in: %{language: "fr"}]] ++ as(world))
      |> Enum.filter(&(&1.product_id == thing(world, :mug).id))

    assert variant.name_in == "Beaker"
  end
end
