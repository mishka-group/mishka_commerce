# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Preparations.ShelfList do
  @moduledoc """
  The rows of the Stock page: the variants of products that are counted and not archived, narrowed by the
  tab, the mark of a ready view and the words typed. Sold out and Low are of live products alone, as on every
  other page.
  """

  use Ash.Resource.Preparation

  require Ash.Query

  alias Ash.Query

  @impl true
  def prepare(query, _opts, _context) do
    query
    |> Query.filter(product.count_stock and product.status != :archived)
    |> tab(Query.get_argument(query, :tab))
    |> mark(Query.get_argument(query, :mark))
    |> text(Query.get_argument(query, :text))
  end

  defp tab(query, nil), do: query
  defp tab(query, :held), do: Query.filter(query, held > 0)
  defp tab(query, :coming), do: Query.filter(query, coming > 0)

  defp tab(query, state) when state in [:sold_out, :low],
    do: Query.filter(query, live and state == ^state)

  defp mark(query, nil), do: query
  defp mark(query, :waiting), do: Query.filter(query, live and waiting > 0)

  defp mark(query, :reorder),
    do: Query.filter(query, live and not is_set and state != :in_stock and coming == 0)

  defp text(query, none) when none in [nil, ""], do: query
  defp text(query, text), do: Query.filter(query, product.found_by(text: ^text))
end
