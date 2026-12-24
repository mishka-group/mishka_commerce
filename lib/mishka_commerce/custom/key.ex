# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Key do
  @moduledoc """
  The key of a custom field or a record type: `custom.` and a word made from its first name. It never changes, since the API,
  an import and a page of the site name the field by it.

      Key.from("Größe", 1)
      #=> "custom.grosse"

  Letters of every script stay. Accents of Latin letters go, anything between two words is `_`, and a key never starts with a
  digit.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  @start "custom."
  @most 40
  @folded %{
    "ß" => "ss",
    "æ" => "ae",
    "œ" => "oe",
    "ø" => "o",
    "ł" => "l",
    "đ" => "d",
    "ð" => "d",
    "þ" => "th",
    "ı" => "i"
  }

  @doc "The key a name gives. `number` is for a name with no letter at all."
  @spec from(String.t() | nil, pos_integer()) :: String.t()
  def from(name, number) do
    word =
      name
      |> to_string()
      |> String.downcase()
      |> String.graphemes()
      |> Enum.map_join(&plain/1)
      |> String.replace(~r/[^\p{L}\p{M}\p{N}]+/u, "_")
      |> String.trim("_")
      |> String.slice(0, @most - 2)
      |> String.trim_trailing("_")

    @start <> word(word, number)
  end

  defp word("", number), do: "field_#{number}"
  defp word(word, _number), do: if(word =~ ~r/^\p{L}/u, do: word, else: "f_" <> word)

  defp plain(letter) when is_map_key(@folded, letter), do: @folded[letter]

  defp plain(letter) do
    case :unicode.characters_to_nfd_binary(letter) do
      <<first, _accents::binary>> when first in ?a..?z -> <<first>>
      _another_script -> letter
    end
  end

  @doc "What is wrong with a key a person typed, or nil."
  @spec problem(String.t()) :: String.t() | nil
  def problem(@start <> <<_one, _more::binary>> = key) do
    word = String.replace_prefix(key, @start, "")

    cond do
      not (word =~ ~r/^\p{L}[\p{L}\p{M}\p{N}_]*$/u) ->
        dgettext_noop(
          "errors",
          "has letters of any language, digits and _ only after custom. and starts with a letter"
        )

      String.length(word) > @most ->
        dgettext_noop("errors", "has at most 40 signs after custom.")

      true ->
        nil
    end
  end

  def problem(_another),
    do:
      dgettext_noop(
        "errors",
        "starts with custom. and has a name after it, such as custom.glaze"
      )
end
