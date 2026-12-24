# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Same do
  @moduledoc """
  Compares the row of a file with what the list has now, so only what differs is written. A spreadsheet writes `28.00` as `28` and
  `yes` as `Yes`, which is no difference.
  """

  alias MishkaCommerce.Io.Mapping

  @doc "The cells of `given` that are not as in `shown`. A column that is only for reading, or that the list does not have, is not one."
  @spec changed(map(), map(), [Mapping.column()]) :: map()
  def changed(given, shown, columns) do
    for %{name: name, kind: kind} <- columns,
        kind != :read_only,
        {:ok, cell} <- [Map.fetch(given, name)],
        not same?(kind, cell, text(shown[name])),
        into: %{},
        do: {name, cell}
  end

  defp text(nil), do: ""
  defp text(value), do: to_string(value)

  defp same?(_kind, same, same), do: true
  defp same?(:yes_no, one, other), do: String.downcase(String.trim(one)) == other

  defp same?(:number, one, other) do
    with {one, ""} <- Decimal.parse(String.trim(one)), {other, ""} <- Decimal.parse(other) do
      Decimal.equal?(one, other)
    else
      _no_number -> false
    end
  end

  defp same?(_text, one, other), do: tidy(one) == tidy(other)

  defp tidy(text), do: text |> String.replace("\r\n", "\n") |> String.trim()
end
