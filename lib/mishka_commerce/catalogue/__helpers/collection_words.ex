# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Helpers.CollectionWords do
  @moduledoc """
  A collection's words in a language of its site: what it says in that one or in one that stands in for it
  (`MishkaCommerce.Store.Helpers.ShopLanguages.to_read/2`), else what it says in the main one.

      CollectionWords.in_language(collection, "fa-AF")
      #=> %{name: "فنجان‌ها", note: "Everything for the table."}

  A text has atom keys on the record an action answers and string keys on one read from the database, so both are read.
  """

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Store.Helpers.ShopLanguages

  @doc "The language of a text."
  @spec language(map()) :: String.t() | nil
  def language(text), do: word(text, :language)

  @doc "The name and the line under it, each from the first language that has it, the main one at the end."
  @spec in_language(map(), String.t()) :: %{name: String.t(), note: String.t() | nil}
  def in_language(%{name: name, note: note, site_id: site_id} = collection, language) do
    main = Languages.primary(site_id)

    texts =
      site_id
      |> ShopLanguages.to_read(language)
      |> Enum.take_while(&(&1 != main))
      |> Enum.concat([main])
      |> Enum.map(&text(collection, &1))

    %{name: first(texts, :name) || name, note: first(texts, :note) || note}
  end

  defp first(texts, key), do: Enum.find_value(texts, &word(&1, key))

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
