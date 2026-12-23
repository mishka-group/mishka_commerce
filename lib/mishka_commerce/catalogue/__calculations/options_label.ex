# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.OptionsLabel do
  @moduledoc """
  The values of a variant on one line, in the order of the product's options (`MishkaCommerce.Catalogue.Helpers.Options`): what an
  order and its picker call it. `""` for one with none. With a `language` it is said as who reads in that language sees it
  (`MishkaCommerce.Catalogue.Helpers.OptionWords`), else by the names themselves.

  The order is read as the system: who may see a variant is decided by the read of that row, and it has the values already.
  """

  use Ash.Resource.Calculation

  require Ash.Query

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Helpers.{Options, OptionWords}
  alias MishkaCommerce.Catalogue.OptionType
  alias MishkaCommerce.Store.Helpers.ShopLanguages

  @impl true
  def load(_query, _opts, _context), do: [:site_id, :product_id, :option_values]

  @impl true
  def calculate(variants, _opts, %{arguments: arguments}) do
    options =
      variants
      |> Enum.group_by(& &1.site_id, & &1.product_id)
      |> Enum.flat_map(fn {site_id, products} ->
        site_id |> options(Enum.uniq(products)) |> said(site_id, arguments[:language])
      end)
      |> Enum.group_by(& &1.product_id)

    Enum.map(variants, &(Options.label(&1.option_values, options[&1.product_id] || []) || ""))
  end

  defp said(options, _site_id, nil), do: options

  defp said(options, site_id, language) do
    languages =
      site_id |> ShopLanguages.to_read(language) |> OptionWords.up_to(Languages.primary(site_id))

    for option <- options do
      %{product_id: option.product_id, name: option.name, position: option.position}
      |> Map.put(:words, OptionWords.in_language(option, languages).values)
    end
  end

  defp options(site_id, products) do
    OptionType
    |> Ash.Query.filter(product_id in ^products)
    |> Ash.Query.select([:product_id, :name, :values, :texts, :position])
    |> Ash.read!(tenant: site_id, authorize?: false)
  end
end
