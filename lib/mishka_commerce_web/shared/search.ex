# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.Search do
  @moduledoc """
  The search box of a list whose resource finds by a private calculation `found_by(text)`, for what can be neither filtered
  nor sorted by from outside:

      filter :q, :text do
        apply &MishkaCommerceWeb.Shared.Search.by/3
      end
  """

  require Ash.Query

  alias MishkaCommerce.Buyers.Helpers

  @doc "The rows that hold the text. An empty box asks nothing."
  @spec by(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def by(query, text, _state) when is_binary(text) do
    case text |> String.trim() |> String.slice(0, 200) do
      "" -> query
      text -> Ash.Query.filter(query, found_by(text: ^Helpers.sought(text)))
    end
  end

  def by(query, _none, _state), do: query
end
