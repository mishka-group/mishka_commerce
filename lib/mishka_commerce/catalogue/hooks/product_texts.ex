# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Hooks.ProductTexts do
  @moduledoc """
  The products on the page Languages and currencies (`MishkaCommerce.Plugin.Texts`): how many have their words in each
  language, and which have not. A product is written in a language when it has a name there, and a description when it
  has one in the main language. An archived one is not counted.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.Texts,
    key: "products",
    label: gettext_noop("Products"),
    summary: gettext_noop("The names and descriptions of the products."),
    order: 10

  import Ash.Expr, only: [expr: 1]

  require Ash.Query

  alias MishkaCmsCore.Runtime.Languages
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

  defp written(language, main) do
    expr(
      exists(texts, language == ^language and not is_nil(name)) and
        (exists(texts, language == ^language and not is_nil(description)) or
           not exists(texts, language == ^main and not is_nil(description)))
    )
  end

  # TODO: `path` is the product's page with this language open, once lane 3.2 has it.
  @impl true
  def missing(site_id, language, limit) do
    main = Languages.primary(site_id)

    products()
    |> Ash.Query.filter(not (^written(language, main)))
    |> Ash.Query.sort(inserted_at: :desc)
    |> Ash.Query.limit(limit)
    |> Ash.Query.load(:texts)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(&gap(&1, language, main))
  end

  defp gap(%{id: id, texts: texts}, language, main) do
    words = Map.new(texts, &{&1.language, &1})
    {what, state} = lacks(words[language], words[main])
    %{id: id, name: words[main].name, what: what, state: state, path: nil}
  end

  defp lacks(%{name: name}, _main) when is_binary(name),
    do: {gettext("Description"), :partly}

  defp lacks(_no_name, %{description: nil}), do: {gettext("Name"), :not_started}
  defp lacks(_no_name, _main), do: {gettext("Name and description"), :not_started}
end
