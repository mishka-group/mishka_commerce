# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Hooks.ProductTexts do
  @moduledoc """
  The products on the page Languages and currencies (`MishkaCommerce.Plugin.Texts`): how many have their words in each
  language, and which have not. A product is written in a language when it has a name there, a description when it
  has one in the main language, and its options have their words. An archived one is not counted. One with nothing in the main language yet, as after the site
  changed that, is called by the first name it has, and is asked for what that text has.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.Texts,
    key: "products",
    label: gettext_noop("Products"),
    summary: gettext_noop("The names and descriptions of the products."),
    order: 10

  import Ash.Expr, only: [expr: 1]

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Helpers.Names
  alias MishkaCommerce.Catalogue.Product

  @impl true
  def counts(site_id, languages) do
    main = Languages.primary(site_id)
    all = count(products(), site_id)

    Map.new(languages, fn language ->
      done = products() |> Ash.Query.filter(^written(language, main)) |> count(site_id)
      {language, {done, all}}
    end)
  end

  defp count(query, site_id), do: Ash.count!(query, tenant: site_id, authorize?: false)

  defp products, do: Ash.Query.filter(Product, status != :archived)

  defp written(main, main), do: worded(main, main)

  defp written(language, main) do
    expr(^worded(language, main) and not exists(options, not written_in(language: ^language)))
  end

  defp worded(language, main) do
    expr(
      exists(texts, language == ^language and not is_nil(name)) and
        (exists(texts, language == ^language and not is_nil(description)) or
           not exists(texts, language == ^main and not is_nil(description)))
    )
  end

  @impl true
  def missing(site_id, language, limit) do
    languages = [main | _others] = Languages.site(site_id)

    products()
    |> Ash.Query.filter(not (^written(language, main)))
    |> Ash.Query.sort(inserted_at: :desc)
    |> Ash.Query.limit(limit)
    |> Ash.Query.load([:texts, options: [written_in: %{language: language}]])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(&gap(&1, language, languages))
  end

  defp gap(%{id: id, texts: texts, options: options}, language, languages) do
    text = Enum.find(texts, &(&1.language == language))
    options? = language != hd(languages) and Enum.any?(options, &(not &1.written_in))
    {words, state} = lacks(text, Names.first(texts, languages))
    what = Localized.list(words ++ if(options?, do: [gettext("Options")], else: []))

    name = Names.of(texts, languages).name || gettext("No name yet")
    path = "/admin/dashboard/commerce/products/#{id}/edit?language=#{language}"
    %{id: id, name: name, what: what, state: state, path: path}
  end

  defp lacks(%{name: name} = text, first) when is_binary(name) do
    if is_binary(first.description) and is_nil(text.description),
      do: {[gettext("Description")], :partly},
      else: {[], :partly}
  end

  defp lacks(_no_name, %{description: text}) when is_binary(text),
    do: {[gettext("Name and description")], :not_started}

  defp lacks(_no_name, _first), do: {[gettext("Name")], :not_started}
end
