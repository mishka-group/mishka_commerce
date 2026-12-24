# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Wrong do
  @moduledoc """
  Why an action refused a record of a file, as the problems of its rows (`t:MishkaCommerce.Io.Mapping.problem/0`): a sentence for each
  error, worded as a form words it, at the line it is about and at the column that has the name of its field.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Io.Mapping
  alias MishkaCommerceWeb.Shared.Refusal

  @doc """
  The problems of `error` for the `rows` it is about. `variants` are the lines of the variants in the order they were given, since an
  error of `content` says which one it means.
  """
  @spec of(term(), [Mapping.row()], [pos_integer()]) :: {:error, [Mapping.problem()]}
  def of(error, [%{line: first, cells: cells} | _more], variants \\ []) do
    problems =
      error
      |> errors()
      |> Enum.map(&{line(&1, variants, first), column(&1, cells), sentence(&1)})
      |> Enum.uniq()

    {:error, problems}
  end

  defp errors(%{errors: [_ | _] = errors}), do: Enum.flat_map(errors, &errors/1)
  defp errors(error), do: [error]

  defp line(%{path: [:content, :variants, index | _more]}, variants, first)
       when is_integer(index),
       do: Enum.at(variants, index, first)

  defp line(_error, _variants, first), do: first

  defp column(%{field: field}, cells) when is_atom(field) and not is_nil(field) do
    name = to_string(field)
    if is_map_key(cells, name), do: name
  end

  defp column(_error, _cells), do: nil

  defp sentence(%Ash.Error.Forbidden.Placeholder{} = error), do: not_allowed(error)
  defp sentence(%{class: :forbidden} = error), do: not_allowed(error)
  defp sentence(error), do: Refusal.sentence(%{errors: [error]})

  defp not_allowed(_error), do: gettext("You may not make this change.")
end
