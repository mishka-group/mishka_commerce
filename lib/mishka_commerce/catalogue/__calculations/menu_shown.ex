# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.MenuShown do
  @moduledoc "How many products of a collection the site shows, for all the rows at once."

  use Ash.Resource.Calculation

  alias MishkaCommerce.Catalogue.Collections

  @impl true
  def load(_query, _opts, _context), do: [:site_id, :kind, :match, :rules]

  @impl true
  def calculate(entries, _opts, _context) do
    standings = Collections.standings(entries)
    Enum.map(entries, &standings[&1.id].shown)
  end
end
