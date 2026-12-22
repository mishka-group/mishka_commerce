# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Calculations.Standing do
  @moduledoc "How many buyers a segment has now, of how many (`MishkaCommerce.Buyers.Segments.counts/2`)."

  use Ash.Resource.Calculation

  alias MishkaCommerce.Buyers.Segments

  @impl true
  def load(_query, _opts, _context), do: [:id, :conditions, :site_id]

  @impl true
  def calculate(segments, _opts, _context) do
    found =
      segments
      |> Enum.group_by(& &1.site_id)
      |> Enum.flat_map(fn {site_id, own} ->
        Enum.zip(
          Enum.map(own, & &1.id),
          own |> Enum.map(& &1.conditions) |> Segments.counts(site_id)
        )
      end)
      |> Map.new()

    Enum.map(segments, &Map.fetch!(found, &1.id))
  end
end
