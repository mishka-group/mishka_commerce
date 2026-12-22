# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.ProductType do
  @moduledoc """
  The types a store gave its products, for a list to choose from. It has no table: a row is a word that a product of the
  store has, and its id is that word.
  """

  use Ash.Resource, domain: MishkaCommerce, primary_read_warning?: false

  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Helpers.FormStore

  @every_store %{shared: %{private: %{multitenancy: :bypass_all}}}

  actions do
    read :read do
      description "The types of the actor's store, or of every store for a master on All stores."
      primary? true
      pagination offset?: true, required?: false, countable: false

      prepare fn query, %{actor: actor} ->
        rows = if actor, do: rows(FormStore.of(query.tenant, actor), actor), else: []
        Ash.DataLayer.Simple.set_data(query, rows)
      end
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    attribute :id, :string, primary_key?: true, allow_nil?: false, public?: true
  end

  @doc "The types `actor` may choose from in the store `FormStore.of/2` answered."
  @spec rows({:ok, String.t() | nil} | :error, map()) :: [struct()]
  def rows({:ok, site_id}, actor) do
    Product
    |> Ash.Query.for_read(:types, %{}, tenant: site_id, actor: actor)
    |> everywhere(site_id)
    |> Ash.read!()
    |> Enum.map(&struct!(__MODULE__, id: &1.type))
  end

  def rows(_no_store, _actor), do: []

  defp everywhere(query, nil), do: Ash.Query.set_context(query, @every_store)
  defp everywhere(query, _site_id), do: query
end
