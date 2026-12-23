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

  import Ash.Expr, only: [expr: 1]
  require Ash.Query

  alias MishkaCommerce.Settings

  @impl true
  def prepare(query, _opts, _context) do
    if hides?(query.tenant), do: Ash.Query.filter(query, ^left()), else: query
  end

  @doc "The expression over a product that is true while the site of the store shows it: live, and with what the store asks."
  @spec shown(String.t()) :: term()
  def shown(site_id),
    do: if(hides?(site_id), do: expr(status == :live and ^left()), else: expr(status == :live))

  defp hides?(site_id), do: Settings.get("commerce.stock.hide_sold_out", site_id)

  @doc "The expression over a product that is true for one a buyer can order: not sold out, or sold ahead."
  @spec left() :: term()
  def left, do: expr(sold_out_way == :pre_order or not sold_out)
end
