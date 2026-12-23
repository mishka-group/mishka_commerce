# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Preparations.OwnFile do
  @moduledoc "Reads a file that is about the person who asks: its id is theirs, and any other id finds nothing."

  use Ash.Resource.Preparation

  alias Ash.{DataLayer.Simple, Query}

  @impl true
  def prepare(query, _opts, %{actor: actor}) do
    Query.before_action(query, fn query ->
      with {:ok, id} <- Ash.Filter.fetch_simple_equality_predicate(query.filter, :id),
           %{id: ^id} <- actor do
        Simple.set_data(query, [struct(query.resource, id: id, row: actor)])
      else
        _not_theirs -> Simple.set_data(query, [])
      end
    end)
  end
end
