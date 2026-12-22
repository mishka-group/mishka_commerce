# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.Extra do
  @moduledoc "How the Commerce column types read the options of a column's `ui do extra … end`."

  @doc "The option `key` of `column`, or `default`."
  @spec get(map(), atom(), term()) :: term()
  def get(column, key, default \\ nil)

  def get(%{ui: %{extra: extra}}, key, default) when is_map(extra),
    do: Map.get(extra, key, default)

  def get(_column, _key, default), do: default

  @doc """
  What the option `key` names on `record`: a field of it, or what `{module, function}` makes of it.
  """
  @spec read(map(), atom(), map()) :: term()
  def read(column, key, record) do
    case get(column, key) do
      nil -> nil
      field when is_atom(field) -> Map.get(record, field)
      {module, function} -> apply(module, function, [record])
    end
  end
end
