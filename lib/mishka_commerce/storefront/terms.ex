# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Terms do
  @moduledoc """
  What a visitor typed in the search box, made into words the database can look for.

      Terms.typed("  Blue   MUG ")   #=> "blue mug"
      Terms.query("blue mug", places: ["name", "text"], same: [["mug", "cup"]])
      #=> "('blue':*) & ('mug':* | 'cup':*)"

  Every word has to be in the product, in its name or its text, and the start of one is enough. A word of a line of the
  store's words that mean the same (`commerce.storefront.same_words`) finds the others of its line too.

  A word is always written between quotes and none of it is read as a rule of the search, whatever was typed.
  """

  @most_words 8
  @longest 100
  @weights %{"name" => "A", "text" => "B"}

  @doc "The search as it is counted and looked for: small letters, one space, at most #{@longest} letters."
  @spec typed(term()) :: String.t()
  def typed(text) when is_binary(text) do
    if String.valid?(text) do
      text
      |> String.replace(~r/[\p{C}\s]+/u, " ")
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
  def words(typed), do: typed |> String.split(" ", trim: true) |> Enum.take(@most_words)

  @doc "What a SKU or a tag is compared with: each word, and all of it."
  @spec codes(String.t()) :: [String.t()]
  def codes(typed), do: Enum.uniq([typed | words(typed)])

  @doc """
  The words as PostgreSQL reads them. `places:` is where to look, `name` and `text`; with neither, nothing is found by a word.

  With both a word names no place, since PostgreSQL reads every product it found again for a word that names one.
  """
  @spec query(String.t(), keyword()) :: String.t()
  def query(typed, opts) do
    weights = weights(opts[:places] || [])
    typed |> words() |> parts(opts[:same] || []) |> Enum.map_join(" & ", &either(&1, weights))
  end

  @doc "The same search, in the names alone."
  @spec in_names(String.t()) :: String.t()
  def in_names(terms), do: String.replace(terms, ~r/':\*(?![ABD])/, "':*A")

  defp weights(places) do
    case for(place <- places, weight = @weights[place], do: weight) do
      [] -> "D"
      [one] -> one
      _everywhere -> ""
    end
  end

  defp parts([], _same), do: []

  defp parts(words, same) do
    {phrases, taken} = longest(words, same)
    [phrases | words |> Enum.drop(taken) |> parts(same)]
  end

  defp longest(words, same) do
    found =
      for line <- same,
          phrase <- line,
          said = String.split(phrase, " ", trim: true),
          said != [] and List.starts_with?(words, said),
          do: {line, length(said)}

    case Enum.max_by(found, &elem(&1, 1), fn -> nil end) do
      nil -> {[hd(words)], 1}
      match -> match
    end
  end

  defp either(phrases, weights),
    do: "(" <> Enum.map_join(phrases, " | ", &phrase(&1, weights)) <> ")"

  defp phrase(phrase, weights) do
    case String.split(phrase, " ", trim: true) do
      [word] -> quoted(word, weights)
      words -> "(" <> Enum.map_join(words, " & ", &quoted(&1, weights)) <> ")"
    end
  end

  defp quoted(word, weights),
    do: "'" <> String.replace(word, ["'", "\\"], " ") <> "':*" <> weights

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
