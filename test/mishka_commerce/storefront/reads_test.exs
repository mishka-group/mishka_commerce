# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.ReadsTest do
  @moduledoc "A visitor whose language a product has no words in reads the first it has, and search engines are told where those belong."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Storefront

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.{Languages, PageSource, Seo, Translation, Translations}
  alias MishkaCmsCore.Runtime.States.TranslationsState
  alias MishkaCommerce.Storefront.{Area, Hooks, Items, Kit, Pages, Visitor, Words}
  alias MishkaCommerce.Test

  @languages ["en", "fr", "fr-CA", "de"]

  defp shop do
    world = world() |> store(:tea, languages: @languages) |> shop_pages() |> person(:visitor)
    said = &%{language: &1, name: unique(&2), state: :live, description: &3}

    world
    |> live(:mug, texts: [said.("en", "Mug", "Clay."), said.("fr", "Tasse", "Argile.")])
    |> live(:bowl, texts: [said.("en", "Bowl", "Glass.")])
    |> live(:jug,
      texts: [said.("en", "Jug", "Tin."), %{said.("fr", "Aaa", "Fer.") | state: :draft}]
    )
  end

  defp names(world, address, language) do
    for %{name: name} <- listing(world, address, language: language).items,
        do: name |> String.split(~r/[^[:alpha:]]/u) |> hd()
  end

  defp slug(world, name, language) do
    texts = Ash.load!(thing(world, name), :texts, tenant: site_id(world), authorize?: false).texts
    Enum.find_value(texts, &(&1.language == language && &1.slug))
  end

  defp head(world, record, path, params) do
    page = %{path: path, section: "commerce", language: params["lang"], title: "x"}
    facts = [site_id: site_id(world), params: params]

    given =
      PageSource.given(page, facts ++ [current_user: nil, extra: %{"record" => record}])

    {:reply, :halt, %{source: source}} = Hooks.PageSource.call(Map.put(given, :held, :no_visit))

    given =
      page
      |> Map.put(:seo, %{description: nil, schema: []})
      |> Seo.given(facts ++ [record: record, source: source])

    {:reply, :halt, answered} = Hooks.PageSeo.call(given)
    Seo.accept(answered, given)
  end

  test "a list has every product, each in the nearest words, and is in the order of what is read" do
    world = shop()

    assert names(world, "sort=name", "fr-CA") == ["Bowl", "Jug", "Tasse"]
    assert names(world, "sort=name", "de") == ["Bowl", "Jug", "Mug"]
    assert names(world, "sort=name", "en") == ["Bowl", "Jug", "Mug"]
  end

  test "a search looks in the words that are shown and in no others" do
    world = shop()

    assert names(world, "q=argile", "fr-CA") == ["Tasse"]
    assert names(world, "q=clay", "fr-CA") == []
    assert names(world, "q=glass", "fr-CA") == ["Bowl"]
    assert names(world, "q=tasse", "de") == []
    assert names(world, "q=fer", "fr") == []
  end

  test "its page answers in every language at the address of the words it is shown in" do
    world = shop()
    canadian = visitor(world, language: "fr-CA")

    assert {:ok, %{name: "Tasse" <> _}, _} = Items.page(canadian, slug(world, :mug, "fr"), nil)
    assert {:ok, %{name: "Bowl" <> _}, _} = Items.page(canadian, slug(world, :bowl, "en"), nil)
    assert Items.page(canadian, slug(world, :mug, "en"), nil) == :error

    moved = %{
      record: "commerce:product",
      site_id: site_id(world),
      params: %{"lang" => "fr-CA", "slug" => slug(world, :mug, "en")}
    }

    assert {:reply, {to, 301}} = Hooks.PageMoved.call(nil, moved)
    assert String.ends_with?(to, "/shop/" <> slug(world, :mug, "fr"))
  end

  test "the head names the address of the words, and only the languages there are" do
    world = shop()
    params = %{"lang" => "fr-CA", "slug" => slug(world, :mug, "fr")}
    head = head(world, "commerce:product", "/:lang/shop/:slug", params)

    assert String.ends_with?(head.url, "/fr/shop/" <> params["slug"])

    assert for(%{attrs: %{"hreflang" => code}} <- head.tags, code != "x-default", do: code) ==
             ["en", "fr"]

    world = collection(world, :gifts, name: "Gifts", texts: [%{language: "fr", name: "Cadeaux"}])
    gifts = thing(world, :gifts).slug

    for {language, title, address} <- [
          {"fr-CA", "Cadeaux", "/fr/shop/c/" <> gifts},
          {"de", "Gifts", "/shop/c/" <> gifts}
        ] do
      asked = %{"lang" => language, "slug" => gifts}
      head = head(world, "commerce:collection", "/:lang/shop/c/:slug", asked)
      assert head.title == title
      assert String.ends_with?(head.url, address)
      refute head.url =~ language
    end
  end

  test "who asks for a language the shop does not show reads the nearest it does" do
    world = shop()
    Test.put!(store(world), "commerce.languages.hidden", ["fr-CA"])

    assert %Visitor{language: "fr", reads: ["fr", "en" | _]} = visitor(world, language: "fr-CA")
    assert %Visitor{language: "en"} = Visitor.of(site_id(world), nil)
    assert %Visitor{language: "en"} = Visitor.of(site_id(world), "not a language")
  end

  test "every word of the shop is a row of the site in each of its languages, and is English until somebody translates it" do
    world = world() |> store(:tea, languages: ["en", "ar", "es"])
    :ok = Words.ensure!(site_id(world))

    for language <- ["ar", "es"] do
      rows = rows(world, language)
      assert Area.words() -- Map.keys(rows) == []
      assert Enum.all?(rows, fn {_key, value} -> value in [nil, ""] end)
    end

    Translations.put_site(site_id(world))
    assert Languages.speaking("ar", fn -> Words.stock(:sold_out) end) == "Sold out"
    translated(world, "ar", "Sold out", "نفد")
    assert Languages.speaking("ar", fn -> Words.stock(:sold_out) end) == "نفد"
  end

  test "a word somebody wrote is left as it is, whatever is set up again" do
    world = world() |> store(:tea, languages: ["en", "es"])
    :ok = Words.ensure!(site_id(world))
    count = "%{count} products"
    translated(world, "es", "Shop", "Mi tienda")
    translated(world, "en", count, "{$count} things")
    before = {rows(world, "en"), rows(world, "es")}

    :ok = Words.ensure!(site_id(world))
    assert {rows(world, "en"), rows(world, "es")} == before
    assert %{^count => "{$count} things"} = rows(world, "en")
  end

  test "a language the site takes later has every word to translate" do
    world = world() |> store(:tea, languages: ["en"])
    :ok = Words.ensure!(site_id(world))
    world = speaks(world, ["en", "ja"])
    :ok = Words.follow(site_id(world))
    assert Area.words() -- Map.keys(rows(world, "ja")) == []
  end

  test "a count finds the form of the language, at least or exactly" do
    world = world() |> store(:tea, languages: ["en", "ar"])
    :ok = Words.ensure!(site_id(world))
    Translations.put_site(site_id(world))
    _taken_in = :sys.get_state(TranslationsState)

    assert Localized.unmark(Words.count(1, false)) == "1 product"
    assert Localized.unmark(Words.count(1000, true)) == "More than 1,000 products"

    translated(
      world,
      "ar",
      "%{count} products",
      ".input {$count :number}\n.match $count\nfew {{{$count} منتجات}}\n* {{{$count} منتج}}"
    )

    assert Languages.speaking("ar", fn -> Localized.unmark(Words.count(3, false)) end) =~
             "منتجات"
  end

  test "the area names every word the shop says, on a page, in a block or by a rule" do
    asked = Enum.concat([Words.all(), Kit.keys(), Pages.keys()])
    assert Enum.uniq(asked) -- Area.words() == []
    assert Pages.first_words() -- Words.all() == []
    assert "Collections" in Pages.keys()
  end

  defp rows(world, language) do
    Translation
    |> Ash.Query.for_read(:read_any, %{}, authorize?: false)
    |> Ash.Query.filter(site_id == ^site_id(world) and language == ^language)
    |> Ash.read!(page: false, authorize?: false)
    |> Map.new(&{&1.key, &1.value})
  end
end
