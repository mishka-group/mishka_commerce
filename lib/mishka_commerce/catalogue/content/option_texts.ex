# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Content.OptionTexts do
  @moduledoc """
  What an option and its values are called in the other languages of the site, the `texts` of an option in a product's save:
  `%{language: "es", name: "Talla", values: %{"Large" => "Grande"}}`, one a language.

  A word that is empty is left out, and so is a value the option does not have. A row that gives no `texts` keeps those of the values it
  still has, and a language the site has no more keeps its words.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Content
  alias MishkaCommerce.Catalogue.Content.Options
  alias MishkaCommerce.Catalogue.Helpers.{CollectionWords, OptionWords}
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Resources.Types.Language

  @longest 40

  @doc "The `rows` of the options with the texts of what was `given` for each."
  @spec put([Content.row()], [map()], String.t()) ::
          {:ok, [Content.row()]} | {:error, [Content.refusal()]}
  def put(rows, given, site_id) do
    [_main | others] = Languages.site(site_id)
    read = rows |> Enum.zip(given) |> Enum.map(&read(&1, others))

    refusals =
      for {{{row, _attrs}, texts}, index} <- Enum.with_index(read),
          message = wrong(texts, others ++ languages(held(row))),
          do: {index, :texts, message, [most: @longest]}

    if refusals == [],
      do: {:ok, for({{row, attrs}, texts} <- read, do: {row, Map.put(attrs, :texts, texts)})},
      else: {:error, refusals}
  end

  defp read({{row, %{values: values}} = written, given}, others) do
    texts =
      case given do
        %{texts: texts} when is_list(texts) -> texts ++ gone(held(row), others)
        _left_out -> held(row)
      end

    said = texts |> Enum.map(&text(&1, values)) |> Enum.reject(&empty?/1)
    {written, said}
  end

  defp held(nil), do: []
  defp held(%{texts: texts}), do: texts

  defp gone(held, others), do: Enum.reject(held, &(CollectionWords.language(&1) in others))

  defp text(text, values) do
    words =
      for value <- values,
          word = OptionWords.value(text, value),
          word = Options.tidy(word),
          word != "",
          into: %{},
          do: {value, word}

    %{
      language: text |> CollectionWords.language() |> Language.known(),
      name: filled(Options.tidy(Shapes.at(text, :name))),
      values: words
    }
  end

  defp filled(""), do: nil
  defp filled(name), do: name

  defp empty?(%{name: name, values: values}), do: is_nil(name) and values == %{}

  defp languages(texts), do: Enum.map(texts, &CollectionWords.language/1)

  defp wrong(texts, known) do
    languages = languages(texts)

    cond do
      Enum.any?(languages, &(&1 not in known)) ->
        dgettext_noop("errors", "has a language that is not another one of this site")

      Enum.uniq(languages) != languages ->
        dgettext_noop("errors", "has a language twice")

      Enum.any?(texts, &long?/1) ->
        dgettext_noop("errors", "has a word of more than %{most} letters")

      true ->
        nil
    end
  end

  defp long?(%{name: name, values: values}),
    do: Enum.any?([name || "" | Map.values(values)], &(String.length(&1) > @longest))

  @doc "The `validator:` of the kept words of the values: a word for each, and nothing else."
  @spec values_field(atom(), term()) :: {:ok, atom(), map()} | {:error, atom(), String.t()}
  def values_field(field, words) do
    if is_map(words) and
         Enum.all?(words, fn {value, word} -> is_binary(value) and is_binary(word) end),
       do: {:ok, field, words},
       else: {:error, field, dgettext_noop("errors", "is not a word for each value")}
  end
end
