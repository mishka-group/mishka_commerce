# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Calculations.Note do
  @moduledoc """
  What a visitor is told of a variant's stock (`MishkaCommerce.Stock.notes/2`), one question for all the
  variants of a page.
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Stock

  @impl true
  def load(_query, _opts, _context), do: [:id, :site_id]

  @impl true
  def calculate(variants, _opts, _context) do
    notes =
      variants
      |> Enum.group_by(& &1.site_id, & &1.id)
      |> Enum.reduce(%{}, fn {site_id, ids}, notes ->
        Map.merge(notes, Stock.notes(ids, site_id))
      end)

    Enum.map(variants, &notes[&1.id])
  end
end
