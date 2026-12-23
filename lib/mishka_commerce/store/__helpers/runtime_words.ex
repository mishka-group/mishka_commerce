# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Helpers.RuntimeWords do
  @moduledoc """
  How many of the words the pages of the shop say (`c:MishkaCommerce.Area.words/0`) are written in a language. They are rows of
  the site (`MishkaCmsCore.Runtime.Translations`), translated on the CMS page Translations and live at once, and not the
  Gettext catalogue, which `MishkaCommerce.Store.Helpers.FixedTexts` counts.

  A word counts as written where a visitor reads it in that language or in one it falls back to
  (`MishkaCmsCore.Runtime.States.TranslationsState.chain/2`), as the page itself finds it: the site's own row, or one of
  every site. English is what the words are written in.
  """

  require Ash.Query

  alias MishkaCmsCore.Runtime.States.TranslationsState
  alias MishkaCmsCore.Runtime.Translation
  alias MishkaCommerce.Areas

  @doc "`{written, all}` of `keys` by language, in one query. `{0, 0}` while the shop has no words of its own."
  @spec counts(String.t(), [String.t()], [String.t()]) :: %{
          String.t() => {non_neg_integer(), non_neg_integer()}
        }
  def counts(site_id, languages, keys \\ Areas.words()) do
    keys = Enum.uniq(keys)
    chains = Map.new(languages, &{&1, TranslationsState.chain(site_id, &1)})
    written = written(site_id, chains |> Map.values() |> Enum.concat() |> Enum.uniq(), keys)

    Map.new(chains, fn {language, chain} ->
      {language, {Enum.count(keys, &said?(&1, language, chain, written)), length(keys)}}
    end)
  end

  defp said?(_key, "en" <> _region, _chain, _written), do: true
  defp said?(key, _language, chain, written), do: Enum.any?(chain, &({key, &1} in written))

  defp written(_site_id, _languages, []), do: MapSet.new()

  defp written(site_id, languages, keys) do
    Translation
    |> Ash.Query.for_read(:read_any, %{}, authorize?: false)
    |> Ash.Query.filter(site_id == ^site_id or is_nil(site_id))
    |> Ash.Query.filter(key in ^keys and language in ^languages and value != "")
    |> Ash.Query.select([:key, :language])
    |> Ash.read!(page: false, authorize?: false)
    |> MapSet.new(&{&1.key, &1.language})
  end
end
