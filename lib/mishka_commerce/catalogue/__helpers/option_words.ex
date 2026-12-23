# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Helpers.OptionWords do
  @moduledoc """
  What an option and its values are called in a language of the site.

      OptionWords.in_language(option, ["es", "en"])
      #=> %{name: "Talla", values: %{"S" => "S", "Large" => "Grande"}}

  An option and a value have one identity, the `name` and the `values` of `MishkaCommerce.Catalogue.OptionType`: a variant, a filter,
  an address and an order name them by it in every language. The words of its `texts` are what a reader sees instead, each from the
  first language that has it. With none there is the identity itself, which is in the main language of the site.
  """

  alias MishkaCommerce.Catalogue.Helpers.CollectionWords

  # What the same of these stands in every language: a number with its unit, and a size of two letters.
  @said ~r/[\x{0370}-\x{1FFF}\x{3040}-\x{D7FF}]|[A-Za-z\x{00C0}-\x{024F}]{3}/u

  @type words :: %{name: String.t(), values: %{String.t() => String.t()}}

  @doc "The words of an option for who reads in `languages`, in that order, ending with the main one."
  @spec in_language(map(), [String.t()]) :: words()
  def in_language(%{name: name, values: values} = option, languages) do
    texts = Enum.map(languages, &CollectionWords.text(option, &1))

    %{
      name: Enum.find_value(texts, name, &CollectionWords.word(&1, :name)),
      values: Map.new(values, &{&1, Enum.find_value(texts, &1, fn text -> value(text, &1) end)})
    }
  end

  @doc "What `text` calls a value, nil when it does not say."
  @spec value(map(), String.t()) :: String.t() | nil
  def value(text, value), do: values(text)[value]

  @doc "The word of `text` for each value it says."
  @spec values(map()) :: %{String.t() => String.t()}
  def values(text), do: CollectionWords.word(text, :values) || %{}

  @doc "The languages up to the main one, whose words are the identity itself."
  @spec up_to([String.t()], String.t()) :: [String.t()]
  def up_to(languages, main), do: Enum.take_while(languages, &(&1 != main)) ++ [main]

  @doc "Whether a value needs a word of its own in another language: not `S`, `XL` or `250 ml`."
  @spec needs_word?(String.t()) :: boolean()
  def needs_word?(value), do: value =~ @said
end
