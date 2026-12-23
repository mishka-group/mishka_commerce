# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Terms do
  @moduledoc """
  What a visitor typed in the search box, made into words the database can look for.

      Terms.typed("  Blue   MUG ")   #=> "blue mug"
      Terms.query("blue mug", [["mug", "cup"]])
      #=> [[["blue"]], [["mug"], ["cup"]]]

  Every word has to be in the product, in its name or its text, and a part of one is enough. A word of a line of the store's
  words that mean the same (`commerce.storefront.same_words`) finds the others of its line too, with or without its accents,
  its vowel marks and its ال.

  A word is sent as a value and none of it is read as a rule of the search, whatever was typed. The sign that joins a Persian word
  to its ending is kept, since it parts the two for the database.
  """

  @most_words 8
  @longest 100

  @doc "The search as it is counted and looked for: small letters, one space, at most #{@longest} letters."
  @spec typed(term()) :: String.t()
  def typed(text) when is_binary(text) do
    if String.valid?(text) do
      text
      |> String.replace(~r/(?!\x{200C})[\p{C}\s]+/u, " ")
      |> String.slice(0, @longest)
      |> String.trim()
      |> String.downcase()
    else
      ""
    end
  end

  def typed(_nothing), do: ""

  @doc "The words of a search, at most #{@most_words}."
  @spec words(String.t()) :: [String.t()]
  def words(typed), do: typed |> spaced() |> Enum.take(@most_words)

  @doc "What a SKU or a tag is compared with: each word, and all of it."
  @spec codes(String.t()) :: [String.t()]
  def codes(typed), do: Enum.uniq([typed | words(typed)])

  @doc """
  The search as the database reads it: every word it has to have, each as the ways to say it, each of those as its words.
  `mishka_commerce_query` of `MishkaCommerce.Storefront.SearchFunctions` makes the question of it.
  """
  @spec query(String.t(), [[String.t()]]) :: [[[String.t()]]]
  def query(typed, same),
    do: typed |> words() |> parts(same) |> Enum.map(fn ways -> Enum.map(ways, &spaced/1) end)

  defp parts([], _same), do: []

  defp parts(words, same) do
    {phrases, taken} = longest(words, same)
    [phrases | words |> Enum.drop(taken) |> parts(same)]
  end

  defp longest(words, same) do
    typed = Enum.map(words, &alike/1)

    found =
      for line <- same,
          phrase <- line,
          said = phrase |> spaced() |> Enum.map(&alike/1),
          said != [] and List.starts_with?(typed, said),
          do: {line, length(said)}

    case Enum.max_by(found, &elem(&1, 1), fn -> nil end) do
      nil -> {[hd(words)], 1}
      match -> match
    end
  end

  defp alike(word) do
    word
    |> String.normalize(:nfkd)
    |> String.replace(~r/[\p{Mn}\x{0640}\x{200C}]/u, "")
    |> String.replace(["ى", "ی"], "ي")
    |> String.replace("ک", "ك")
    |> String.replace("ة", "ه")
    |> String.replace(~r/^ال(?=..)/u, "")
  end

  defp spaced(text), do: String.split(text, " ", trim: true)

  @doc """
  The lines a seller typed, `mug = cup = tumbler`, one a line, as lists of small letters; or what is wrong with them.

      Terms.same("mug = cup\\nplate = dish")
      #=> {:ok, [["mug", "cup"], ["plate", "dish"]]}
  """
  @spec same(String.t()) ::
          {:ok, [[String.t()]]}
          | {:error, :too_many_lines | {:one_word | :too_long, pos_integer()}}
  def same(text) when is_binary(text) do
    lines = text |> String.split("\n") |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))

    if Enum.count_until(lines, 41) > 40,
      do: {:error, :too_many_lines},
      else: lines |> Enum.with_index(1) |> Enum.reduce_while({:ok, []}, &line/2)
  end

  defp line({line, number}, {:ok, lines}) do
    words = line |> String.split("=") |> Enum.map(&typed/1) |> Enum.reject(&(&1 == ""))

    cond do
      not match?([_one, _two | _more], words) -> {:halt, {:error, {:one_word, number}}}
      Enum.any?(words, &(String.length(&1) > 30)) -> {:halt, {:error, {:too_long, number}}}
      true -> {:cont, {:ok, lines ++ [Enum.uniq(words)]}}
    end
  end
end
