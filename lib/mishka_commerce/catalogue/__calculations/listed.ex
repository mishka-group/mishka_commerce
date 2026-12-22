# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.Listed do
  @moduledoc """
  What a line of the products list says of a product, worked out for all of its rows at once:

      %{name: "Stoneware mug", other: "Taza de gres", line: "Hand thrown", photo: "/uploads/...",
        variants: 6, set?: false, units: 128, shelves: [:in_stock, :low], sold: 12, waiting: 0,
        from: %Money{}, to: %Money{}, currency: "USD"}

  `name` is in the main language of the product's store, and `other` in its second one when that differs. `units` is
  nothing for a product nobody counts. `shelves` has the stock of each variant it sells, in their order.

  The queries are the same number for one row and for a hundred: one for each relationship, and one for the currencies of
  the stores in view.
  """

  use Ash.Resource.Calculation

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Helpers.{Names, Stores}

  @impl true
  def load(_query, _opts, _context) do
    [
      :site_id,
      :count_stock,
      :is_set,
      :price_from,
      :price_to,
      texts: [:language, :name, :tagline],
      main_photo: [:picture],
      shelf: [:position, :to_sell, :state, :sold_lately, :waiting]
    ]
  end

  @impl true
  def calculate(products, _opts, _context) do
    currencies = products |> Enum.map(& &1.site_id) |> Stores.currencies()
    Enum.map(products, &listed(&1, currencies[&1.site_id]))
  end

  defp listed(product, currency) do
    languages = Languages.site(product.site_id)
    shelf = Enum.sort_by(product.shelf, & &1.position)

    product.texts
    |> Names.of(languages)
    |> Map.merge(%{
      photo: photo(product.main_photo),
      variants: length(shelf),
      set?: product.is_set,
      units: units(product, shelf),
      shelves: Enum.map(shelf, & &1.state),
      sold: -Enum.sum_by(shelf, & &1.sold_lately),
      waiting: Enum.sum_by(shelf, & &1.waiting),
      currency: currency,
      from: Stores.money(product.price_from, currency),
      to: Stores.money(product.price_to, currency)
    })
  end

  defp units(%{count_stock: false}, _shelf), do: nil

  defp units(_counted, shelf),
    do: if(Enum.all?(shelf, & &1.to_sell), do: Enum.sum_by(shelf, & &1.to_sell))

  defp photo(%{picture: %{relative_path: path}}), do: path
  defp photo(_none), do: nil
end
