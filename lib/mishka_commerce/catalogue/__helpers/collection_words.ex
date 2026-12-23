# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Helpers.CollectionWords do
  @moduledoc """
  A collection's words in a language of its site: what it says in that one, else what it says in the main one.

      CollectionWords.in_language(collection, "fa")
      #=> %{name: "فنجان‌ها", note: "Everything for the table."}

  A text has atom keys on the record an action answers and string keys on one read from the database, so both are read.
  """

  @doc "The language of a text."
  @spec language(map()) :: String.t() | nil
  def language(text), do: word(text, :language)

  @doc "The name and the line under it, each in the main language while it has none in `language`."
  @spec in_language(map(), String.t()) :: %{name: String.t(), note: String.t() | nil}
  def in_language(%{name: name, note: note} = collection, language) do
    text = text(collection, language)
    %{name: word(text, :name) || name, note: word(text, :note) || note}
  end

  @doc "The name in `language`, nil while it has none."
  @spec name(map(), String.t()) :: String.t() | nil
  def name(collection, language), do: collection |> text(language) |> word(:name)

  @doc "What a collection says in `language`, `%{}` when nothing."
  @spec text(map(), String.t()) :: map()
  def text(%{texts: texts}, language), do: Enum.find(texts, %{}, &(language(&1) == language))

  @doc "A word of a text, nil for an empty one."
  @spec word(map(), atom()) :: String.t() | nil
  def word(text, key) do
    case Map.get(text, key) || Map.get(text, to_string(key)) do
      "" -> nil
      word -> word
    end
  end
end
