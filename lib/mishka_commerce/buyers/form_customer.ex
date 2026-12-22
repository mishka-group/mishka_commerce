# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.FormCustomer do
  @moduledoc """
  Whose page a table or a form of One customer stands on. The page names the customer, on the server: a table
  by its fixed filter (`fixed_filters={%{customer: id}}`), a form by its `defaults`
  (`defaults={%{customer_id: id}}`), so nothing a browser sends says whose row it is.
  """

  require Ash.Query

  @never_sent ["customer_id", "customer_ids", "one_id"]
  @named [:customer_id, :customer_ids, :one_id, :other_id, :country, :version]

  @doc "A table's filter: the rows of the customer the page named, and nobody's when it named none."
  @spec of(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def of(query, customer_id, _state), do: Ash.Query.filter(query, customer_id == ^customer_id)

  @doc "A form's `before_save`: what is saved is of the customer the page handed the form, whatever was sent."
  @spec put(map(), map()) :: map()
  def put(%{"form" => values} = params, %{defaults: defaults}) when is_map(defaults) do
    named = for name <- @named, id = Map.get(defaults, name), into: %{}, do: {to_string(name), id}
    %{params | "form" => values |> Map.drop(@never_sent) |> Map.merge(named)}
  end

  def put(params, _state), do: params
end
