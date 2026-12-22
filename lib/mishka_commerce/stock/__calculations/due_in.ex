# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Calculations.DueIn do
  @moduledoc """
  The days until a `MishkaCommerce.Stock.Batch` is expected, on the calendar of its store, and below nothing once it is
  late. The day it is in a store is read once for each store in the list.
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Helpers.TimeZones

  @impl true
  def load(_query, _opts, _context), do: [:expected_on, :site_id]

  @impl true
  def calculate(batches, _opts, _context) do
    today =
      batches |> Enum.map(& &1.site_id) |> Enum.uniq() |> Map.new(&{&1, TimeZones.today(&1)})

    Enum.map(batches, &Date.diff(&1.expected_on, today[&1.site_id]))
  end
end
