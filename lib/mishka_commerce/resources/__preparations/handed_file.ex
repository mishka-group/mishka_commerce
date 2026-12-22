# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Preparations.HandedFile do
  @moduledoc """
  Reads a file that is made as it is asked for (`MishkaCmsCoreWeb.DownloadController`). Its id is the id of the row it is about, and
  whoever may read that row (`of:`) may have the file: the row is read as that person, of their own store, or of any store
  for a master on All stores.
  """

  use Ash.Resource.Preparation

  alias Ash.{DataLayer.Simple, Query}

  @impl true
  def prepare(query, [of: of], %{actor: actor, tenant: tenant}) do
    Query.before_action(query, fn query ->
      with {:ok, id} <- Ash.Filter.fetch_simple_equality_predicate(query.filter, :id),
           {:ok, row} <- row(of, id, actor, tenant) do
        Simple.set_data(query, [struct(query.resource, id: id, row: row)])
      else
        _not_theirs -> Simple.set_data(query, [])
      end
    end)
  end

  defp row(of, id, actor, nil), do: Ash.get(of, id, action: :master_get, actor: actor)
  defp row(of, id, actor, tenant), do: Ash.get(of, id, actor: actor, tenant: tenant)
end
