# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Calculations.Filled do
  @moduledoc "How many records have a value in a custom field, `%{has: 48, of: 90}`: two counts for a store, however many fields it has."

  use Ash.Resource.Calculation

  alias MishkaCommerce.Custom.{Carriers, Fields}

  @impl true
  def load(_query, _opts, _context), do: [:record, :site_id]

  @impl true
  def calculate(fields, _opts, _context) do
    stores =
      fields
      |> Enum.map(& &1.site_id)
      |> Enum.uniq()
      |> Map.new(&{&1, {Fields.filled(&1), Carriers.counts(&1)}})

    Enum.map(fields, fn %{id: id, record: record, site_id: site_id} ->
      {filled, counts} = stores[site_id]
      %{has: Map.get(filled, id, 0), of: counts[record]}
    end)
  end
end
