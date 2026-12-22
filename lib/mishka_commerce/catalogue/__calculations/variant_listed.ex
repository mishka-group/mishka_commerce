# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.VariantListed do
  @moduledoc """
  What a line of a list of variants says, worked out for all of its rows at once: the price grid of the page Products, and
  the variants of one product.

      %{product: "Stoneware mug", label: "Oat / 250 ml", photo: "/uploads/...", status: :live, currency: "USD",
        weight_unit: :metric, price: %Money{}, before: nil, counted?: true, set?: false, follows_parts?: false, places?: false,
        on_shelf: 18, held: 2, to_sell: 16, state: :in_stock, coming: 0, waiting: 0, sold: 12}

  `label` is nothing for the one variant of a product with no options. `places?` says that the store keeps its stock in more
  than one place, so one number typed for a variant would say too little.
  """

  use Ash.Resource.Calculation

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Helpers.{Names, Options, Stores}

  @shelf [:on_shelf, :held, :to_sell, :state, :coming, :waiting, :sold_lately, :is_set]

  @impl true
  def load(_query, _opts, _context) do
    [
      :site_id,
      :option_values,
      :price_minor,
      :compare_at_minor,
      shelf: @shelf,
      product: [
        :status,
        :count_stock,
        :set_price_way,
        texts: [:language, :name, :tagline],
        options: [:name, :position],
        main_photo: [:picture]
      ]
    ]
  end

  @impl true
  def calculate(variants, _opts, _context) do
    sites = Enum.map(variants, & &1.site_id)
    facts = Stores.facts(sites)
    places = Stores.with_places(sites)
    Enum.map(variants, &listed(&1, facts[&1.site_id], &1.site_id in places))
  end

  defp listed(%{product: product, shelf: shelf} = variant, facts, places?) do
    %{currency: currency, weight_unit: weight_unit} =
      facts || %{currency: nil, weight_unit: :metric}

    names = Names.of(product.texts, Languages.site(variant.site_id))

    %{
      product: names.name,
      label: Options.label(variant.option_values, product.options),
      photo: photo(product.main_photo),
      status: product.status,
      currency: currency,
      weight_unit: weight_unit,
      price: Stores.money(variant.price_minor, currency),
      before: Stores.money(variant.compare_at_minor, currency),
      counted?: product.count_stock,
      set?: shelf.is_set,
      follows_parts?: shelf.is_set and product.set_price_way == :parts,
      places?: places?,
      on_shelf: shelf.on_shelf,
      held: shelf.held,
      to_sell: shelf.to_sell,
      state: shelf.state,
      coming: shelf.coming,
      waiting: shelf.waiting,
      sold: -shelf.sold_lately
    }
  end

  defp photo(%{picture: %{relative_path: path}}), do: path
  defp photo(_none), do: nil
end
