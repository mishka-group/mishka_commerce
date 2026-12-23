# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.Bidi do
  @moduledoc """
  Texts of different directions on one line. A street in Arabic between a postcode and a country in English would
  pull its neighbours to its own side, so each part is isolated (U+2068 and U+2069), as the messages of the CMS
  do with what is put in them.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized

  @typedoc "A text, texts said together, or nothing."
  @type part :: String.t() | [String.t() | nil] | nil

  @doc """
  The parts that say something, each isolated. A part that is a list is said together, with a space between: the
  postcode and the city of an address.
  """
  @spec isolated([part()]) :: [String.t()]
  def isolated(parts), do: parts |> Enum.map(&alone/1) |> Enum.reject(&is_nil/1)

  defp alone(part) when is_binary(part) and part != "", do: "\u2068" <> part <> "\u2069"

  defp alone([_first | _more] = words) do
    case isolated(words) do
      [] -> nil
      words -> Enum.join(words, " ")
    end
  end

  defp alone(_nothing), do: nil

  @doc "The parts as one list in the reader's language, or nil when there are none."
  @spec listed([part()]) :: String.t() | nil
  def listed(parts) do
    case isolated(parts) do
      [] -> nil
      parts -> Localized.list(parts, list_style: :unit)
    end
  end

  @doc "Names as one list in the reader's language, and how many `more` there are: `Moss, Oat, Ink, and 4 more`."
  @spec named([String.t()], non_neg_integer()) :: String.t()
  def named(names, 0), do: Localized.list(names)
  def named(names, more), do: Localized.list(names ++ [gettext("{$count} more", count: more)])

  @doc "The parts with a dot between them, or nil when there are none."
  @spec dotted([part()]) :: String.t() | nil
  def dotted(parts) do
    case isolated(parts) do
      [] -> nil
      parts -> Enum.join(parts, " · ")
    end
  end
end
