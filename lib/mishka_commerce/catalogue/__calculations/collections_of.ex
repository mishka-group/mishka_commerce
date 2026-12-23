# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.CollectionsOf do
  @moduledoc """
  The collections a product is in now, those of a person and those its store's rules make, as `%{id:, name:, kind:, hidden:}` in the
  order they were made. The queries are the same number for one product and for a page of them.
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Catalogue.Collections

  @impl true
  def load(_query, _opts, _context), do: [:site_id]

  @impl true
  def calculate(products, _opts, _context) do
    found =
      products
      |> Enum.group_by(& &1.site_id, & &1.id)
      |> Enum.map(fn {site_id, ids} -> Collections.of_products(ids, site_id) end)
      |> Enum.reduce(%{}, &Map.merge/2)

    for %{id: id} <- products,
        do: Enum.map(found[id] || [], &Map.take(&1, [:id, :name, :kind, :hidden]))
  end
end
