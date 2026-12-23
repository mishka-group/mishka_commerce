# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.FormOrder do
  @moduledoc """
  Whose page a table or a form of One order stands on. The page names the order, on the server: a table by its fixed filter
  (`fixed_filters={%{order: id}}`), a form by its `defaults` (`defaults={%{order_id: id}}`), so nothing a browser sends says whose
  row it is, or which of its versions the person saw.
  """

  require Ash.Query

  @named [:order_id, :seen, :country]

  @doc "A table's filter: the rows of the order the page named."
  @spec of(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def of(query, order_id, _state), do: Ash.Query.filter(query, order_id == ^order_id)

  @doc "A form's `before_save`: what is saved is of the order the page handed the form, whatever was sent."
  @spec put(map(), map()) :: map()
  def put(%{"form" => values} = params, %{defaults: defaults}) when is_map(defaults) do
    named = for name <- @named, value = defaults[name], into: %{}, do: {to_string(name), value}
    sent = Map.drop(values, Enum.map(@named, &to_string/1))
    %{params | "form" => Map.merge(sent, named)}
  end

  def put(params, _state), do: params
end
