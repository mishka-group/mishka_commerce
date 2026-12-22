# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Calculations.StoreTime do
  @moduledoc """
  The moment in the attribute `of` on the clock of the row's own store, for a list that writes a day or a time
  (`MishkaCommerce.Helpers.TimeZones`):

      calculate :store_time, :term, {StoreTime, of: :inserted_at}

  The time zone is read once for each store in the list.
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Helpers.TimeZones

  @impl true
  def load(_query, opts, _context), do: [opts[:of], :site_id]

  @impl true
  def calculate(rows, opts, _context) do
    zones = rows |> Enum.map(& &1.site_id) |> Enum.uniq() |> Map.new(&{&1, TimeZones.of(&1)})

    Enum.map(rows, fn %{site_id: site_id} = row ->
      row |> Map.fetch!(opts[:of]) |> DateTime.shift_zone!(zones[site_id])
    end)
  end
end
