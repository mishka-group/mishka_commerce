# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Helpers.Names do
  @moduledoc "The name of a product out of its texts, for whoever keeps the store."

  @doc """
  The name and the line under it in the main language of the store, and the name in another language when it is
  not the same word: `%{name:, line:, other:}`. A product with no text in the main language is called by the
  first name it has.
  """
  @spec of([map()], [String.t()]) :: %{
          name: String.t() | nil,
          line: String.t() | nil,
          other: String.t() | nil
        }
  def of(texts, [main | others]) do
    by_language = Map.new(texts, &{&1.language, &1})
    text = by_language[main] || List.first(texts) || %{name: nil, tagline: nil}
    other = Enum.find_value(others, &other(by_language[&1], text.name))

    %{name: text.name, line: text.tagline, other: other}
  end

  defp other(%{name: name}, main) when is_binary(name) and name != main, do: name
  defp other(_text, _main), do: nil
end
