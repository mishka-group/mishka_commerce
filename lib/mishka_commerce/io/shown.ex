# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Shown do
  @moduledoc """
  Narrows a read by what the filters of a page were set to, with the filters of the page's own table, so a file has the rows the person
  saw. A filter the table does not have is left out.
  """

  alias MishkaGervaz.Resource.Info.Table

  @doc "The `query` with the `values` of the filters, as `person` set them."
  @spec narrow(Ash.Query.t(), %{String.t() => term()}, map()) :: Ash.Query.t()
  def narrow(query, values, _person) when values == %{}, do: query

  def narrow(%{resource: resource} = query, values, person) do
    resource
    |> Table.filters()
    |> Enum.reduce(query, fn filter, query ->
      case values[to_string(filter.name)] do
        nothing when nothing in [nil, ""] -> query
        value -> by(filter, query, read(filter, value), person)
      end
    end)
  end

  defp read(%{type_module: nil}, value), do: value
  defp read(%{type_module: type} = filter, value), do: type.parse_value(value, filter)

  defp by(_filter, query, nothing, _person) when nothing in [nil, ""], do: query

  defp by(%{apply: apply}, query, value, person) when is_function(apply, 3),
    do: apply.(query, value, %{current_user: person})

  defp by(%{type_module: type} = filter, query, value, _person) when not is_nil(type),
    do: type.build_query(query, Map.get(filter, :source) || filter.name, value, filter)

  defp by(_filter, query, _value, _person), do: query
end
