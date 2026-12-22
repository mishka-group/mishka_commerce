# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Validations.ViewFilters do
  @moduledoc """
  Holds the choice a saved view keeps (`MishkaCommerce.Store.SavedView`) to what a filter form sends:
  at most 40 values under names of plain letters, each a text, a list or a pair of texts, 4,000
  characters together. A list reads the values through its own filters again, so a name it does not
  know is left out there.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset

  @values 40
  @characters 4_000

  @impl true
  def validate(changeset, _opts, _context) do
    kept = %{
      filters: Changeset.get_attribute(changeset, :filters),
      sort: Changeset.get_attribute(changeset, :sort)
    }

    case Enum.find(kept, fn {_field, values} -> not small?(values) end) do
      nil ->
        :ok

      {field, _values} ->
        {:error, field: field, message: dgettext_noop("errors", "is not a choice of filters")}
    end
  end

  defp small?(values) when is_map(values) and map_size(values) <= @values,
    do: Enum.all?(values, &named?/1) and byte_size(Jason.encode!(values)) <= @characters

  defp small?(_values), do: false

  defp named?({name, value}), do: to_string(name) =~ ~r/^[a-z][a-z0-9_]{0,59}$/ and value?(value)

  defp value?(value) when is_binary(value), do: true
  defp value?(values) when is_list(values), do: Enum.all?(values, &is_binary/1)
  defp value?(%{} = pair), do: Enum.all?(pair, fn {_name, value} -> is_binary(value) end)
  defp value?(_other), do: false
end
