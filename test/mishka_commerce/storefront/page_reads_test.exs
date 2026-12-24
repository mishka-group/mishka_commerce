# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.PageReadsTest do
  @moduledoc """
  How much a page of the shop reads for one visitor, from its source to its last block, drawn by the real runtime of the CMS. A
  shop that grows reads no more. The runtime compiles a block into a module of the whole node, so it is `async: false`.
  """

  use MishkaCommerce.Test.Case, async: false

  import MishkaCommerce.Test.{Catalogue, Custom}
  import MishkaCommerce.Test.Storefront
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias MishkaCmsCore.Runtime.{Languages, LiveViewHelpers, Media, PageSource, Seo}
  alias MishkaCmsCore.Runtime.{SiteLayout, Translations}
  alias MishkaCommerce.Storefront.Pages
  alias MishkaCommerce.Test

  @moduletag :integration
  @moduletag timeout: 300_000

  @on_every_page ["commerce-paused-note", "commerce-policy-links", "commerce-currency-pick"]
  @most %{"commerce:shop" => 20, "commerce:product" => 29, "commerce:collection" => 17}

  defp opened(world, record, slug) do
    site = store(world).site
    language = main(world)
    :ok = Translations.put_site(site.id)
    Languages.speak(language)

    %{path: path} =
      page = Enum.find(Pages.definitions(site), &(&1.extra == %{"record" => record}))

    page = Map.merge(page, %{section: "commerce", language: language})
    params = %{"lang" => language, "slug" => slug}
    facts = [site_id: site.id, params: params, current_user: nil, extra: %{"record" => record}]
    source = PageSource.source(page, facts)
    SiteLayout.frame(page, facts ++ [source: source, translations: []])
    Seo.resolve(page, facts ++ [record: record, source: source, url: "https://a.test" <> path])

    assigns = %{
      __changed__: nil,
      site: site.name,
      language: language,
      params: params,
      current_user: nil,
      page_source: source,
      which: "menu"
    }

    for name <- @on_every_page ++ blocks(record), into: %{} do
      html = assigns |> Map.put(:component_name, name) |> LiveViewHelpers.component()
      {name, rendered_to_string(html)}
    end
  end

  defp blocks(record), do: Enum.find(Pages.kinds(), &(&1.record == record)).blocks

  defp grown(world, numbers) do
    Enum.reduce(numbers, world, fn number, world ->
      photo = picture(world)
      options = [%{name: "Size", values: ["S", "L"]}]
      facts = [price: 2800, options: options, photos: [%{media_id: photo}]]
      world = world |> live(:"p#{number}", facts) |> filled(:"p#{number}")
      if rem(number, 3) == 0, do: thrown_away(photo, site_id(world))
      world
    end)
  end

  defp filled(world, name) do
    [variant | _more] = read(world, name, :variants)

    world
    |> person(:owner)
    |> fills(name, %{"custom.finish" => "Oat", "custom.care" => "By hand"})
    |> assert_ok()
    |> thing(:variant, variant)
    |> fills(:variant, %{"custom.batch" => "K-121"})
    |> assert_ok()
    |> person(:visitor)
  end

  defp thrown_away(photo, site_id) do
    opts = [tenant: site_id, authorize?: false]
    Media |> Ash.get!(photo, opts) |> Ash.destroy!(opts)
  end

  defp by_hand(world, name, numbers),
    do: collection(world, name, in_menu: true, products: for(n <- numbers, do: :"p#{n}"))

  defp by_rule(world, name),
    do: collection(world, name, in_menu: true, rules: [{"price", "under", 3000}])

  defp seen(world) do
    [%{slug: slug}] =
      Ash.load!(thing(world, :p1), :texts, tenant: site_id(world), authorize?: false).texts

    slugs = %{"commerce:product" => slug, "commerce:collection" => thing(world, :first).slug}

    for {record, _most} <- @most, into: %{} do
      opened(world, record, slugs[record])
      {record, Test.queries(fn -> opened(world, record, slugs[record]) end)}
    end
  end

  test "a page reads no more for eight products or a hundred than for one" do
    world =
      world()
      |> store(:kiln)
      |> furnished()
      |> shop_pages()
      |> field(:finish, kind: "choice", choices: ["Oat", "Moss"], places: [:shop, :filter])
      |> field(:care, places: [:shop])
      |> field(:batch, record: :variant, places: [:shop])
      |> grown(1..1)
      |> by_hand(:first, [1])

    one = seen(world)
    world = world |> grown(2..8) |> by_rule(:second) |> by_hand(:third, 8..1//-1)
    eight = seen(world)
    world = world |> grown(9..100) |> by_rule(:fourth) |> by_hand(:fifth, 100..1//-1)
    hundred = seen(world)

    made =
      for {record, _most} <- @most,
          do: {record, for(stage <- [one, eight, hundred], do: elem(stage[record], 1))}

    over = for {record, counts} <- made, Enum.max(counts) > @most[record], do: record
    assert over == [], inspect(made)

    {shop, _queries} = hundred["commerce:shop"]
    {product, _queries} = hundred["commerce:product"]
    assert cards(shop["commerce-product-list"]) == 24
    assert cards(product["commerce-related-products"]) > 0

    assert shop["commerce-collection-list"]
           |> LazyHTML.from_fragment()
           |> LazyHTML.query("img")
           |> Enum.count() == 5
  end

  defp cards(html) do
    html
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("[data-role=commerce-card]")
    |> Enum.count()
  end
end
