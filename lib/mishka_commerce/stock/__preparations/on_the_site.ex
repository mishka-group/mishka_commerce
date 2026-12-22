# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Preparations.OnTheSite do
  @moduledoc """
  Leaves a product whose every variant is sold out off the site, in a store that says so
  (`commerce.stock.hide_sold_out`). One that is sold ahead stays. Its status is live all the same, and it is back
  with its first unit. It is on a visitor's reads of `MishkaCommerce.Catalogue.Product`.
  """

  use Ash.Resource.Preparation

  require Ash.Query

  alias MishkaCommerce.Settings

  @impl true
  def prepare(query, _opts, _context) do
    case Settings.get("commerce.stock.hide_sold_out", query.tenant) do
      true -> Ash.Query.filter(query, sold_out_way == :pre_order or not sold_out)
      _shown -> query
    end
  end
end
