# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Helpers.Names do
  @moduledoc "The name of a product out of its texts, for whoever keeps the store."

  @doc """
  The name and the line under it in the main language of the store, and the name in another language when it is
  not the same word: `%{name:, line:, other:}`. A product with no name in the main language is called by the
  first one it has, in the order of `languages`.
  """
  @spec of([map()], [String.t()]) :: %{
          name: String.t() | nil,
          line: String.t() | nil,
          other: String.t() | nil
        }
  def of(texts, [_main | others] = languages) do
    by_language = Map.new(texts, &{&1.language, &1})
    text = first(texts, languages) || %{name: nil, tagline: nil}
    other = Enum.find_value(others, &other(by_language[&1], text.name))

    %{name: text.name, line: text.tagline, other: other}
  end

  defp other(%{name: name}, first) when is_binary(name) and name != first, do: name
  defp other(_text, _first), do: nil

  @doc """
  The first text with a name in the order of `languages` (`MishkaCommerce.Store.Helpers.ShopLanguages.to_read/2` for a
  buyer), one in a language the site has no more after those, and nil when no text has one.
  """
  @spec first([map()], [String.t()]) :: map() | nil
  def first(texts, languages) do
    named = Enum.filter(texts, &is_binary(&1.name))
    by_language = Map.new(named, &{&1.language, &1})
    Enum.find_value(languages, &by_language[&1]) || List.first(named)
  end
end
