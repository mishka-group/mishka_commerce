# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Countries do
  @moduledoc """
  Every country by its ISO 3166 code, with its name in the reader's language and the part of the world it is in. The
  field that picks some is `MishkaCommerceWeb.FieldTypes.Countries`.

      Countries.name("DE")
      #=> "Germany"

  `"*"` stands for every country that nobody named, as a zone of the delivery uses it.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized

  @rest "*"
  @not_countries ~w(AC AQ BV CP CQ DG EA HM IC TA)a

  leaves = fn leaves, code ->
    case Localize.Territory.children(code) do
      {:ok, children} -> Enum.flat_map(children, &leaves.(leaves, &1))
      {:error, _no_children} -> [code]
    end
  end

  @regions [
             {"americas", :"019"},
             {"europe", :"150"},
             {"asia", :"142"},
             {"oceania", :"009"},
             {"africa", :"002"}
           ]
           |> Map.new(fn {region, code} ->
             codes = leaves |> then(& &1.(&1, code)) |> Enum.uniq()
             {region, Enum.map(codes -- @not_countries, &to_string/1)}
           end)
           |> Map.put("gulf", ~w(AE BH KW OM QA SA))

  @countries @regions |> Map.values() |> List.flatten() |> Enum.uniq() |> Enum.sort()

  @doc "The code of every country."
  @spec codes() :: [String.t()]
  def codes, do: @countries

  @doc "The `validator:` of a field that holds one code, taken as people type it. Whether it may be empty the field says."
  @spec valid(atom(), term()) ::
          {:ok, atom(), String.t() | nil} | {:error, atom(), String.t()}
  def valid(field, nil), do: {:ok, field, nil}

  def valid(field, typed) when is_binary(typed) do
    code = typed |> String.trim() |> String.upcase()
    if code in @countries, do: {:ok, field, code}, else: no_country(field)
  end

  def valid(field, _no_code), do: no_country(field)

  defp no_country(field), do: {:error, field, dgettext_noop("errors", "is not a country")}

  @doc "Every country as the choices of a field that takes one, `{name, code}` by name."
  @spec choices() :: [{String.t(), String.t()}]
  def choices, do: @countries |> Enum.map(&{name(&1), &1}) |> Localized.sort_by(&elem(&1, 0))

  @doc "What a country is called in the reader's language, or its code when it has no name."
  @spec name(String.t()) :: String.t()
  def name(@rest), do: gettext("The rest of the world")

  def name(code) do
    case Localize.Territory.display_name(code) do
      {:ok, name} -> name
      {:error, _unknown} -> code
    end
  end

  @doc "Whether a country is in a part of the world: `americas`, `europe`, `asia`, `oceania`, `africa` or `gulf`. `all` is every one."
  @spec in_region?(String.t(), String.t()) :: boolean()
  def in_region?(code, region) when is_map_key(@regions, region), do: code in @regions[region]
  def in_region?(_code, _all), do: true

  @doc "Whether somebody who types `search` means the country: a part of its name, or its code."
  @spec found?(String.t(), String.t(), String.t()) :: boolean()
  def found?(_code, _name, ""), do: true

  def found?(code, name, search) do
    words = plain(search)
    String.contains?(plain(name), words) or plain(code) == words
  end

  defp plain(text),
    do:
      text
      |> String.trim()
      |> String.normalize(:nfd)
      |> String.replace(~r/\p{Mn}/u, "")
      |> String.downcase()
end
