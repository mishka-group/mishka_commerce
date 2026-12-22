# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Helpers.ShopTexts do
  @moduledoc """
  What of a store is written in each of its languages, asked of the plugins of `MishkaCommerce.Plugin.Texts` that
  are on for it. One that fails is left out and written to the log.
  """

  alias MishkaCommerce.Failure
  alias MishkaCommerce.Plugin.Texts
  alias MishkaCommerce.Plugins

  @typedoc "One bar of a language: what it counts, how many are written, and of how many."
  @type part :: %{
          key: String.t(),
          label: String.t(),
          done: non_neg_integer(),
          all: non_neg_integer()
        }

  @doc "The bars of each language."
  @spec counts(String.t(), [String.t()]) :: %{String.t() => [part()]}
  def counts(site_id, languages) do
    counted =
      for plugin <- sources(site_id),
          counts = asked(plugin, fn -> plugin.counts(site_id, languages) end) do
        {plugin.info(), counts}
      end

    Map.new(languages, fn language ->
      {language,
       for {%{key: key, label: label}, %{^language => {done, all}}} <- counted do
         %{key: key, label: label, done: done, all: all}
       end}
    end)
  end

  @doc "What is missing in `language`, at most `limit` of each source, the first to write at the top."
  @spec missing(String.t(), String.t(), pos_integer()) :: [Texts.gap()]
  def missing(site_id, language, limit) do
    site_id
    |> sources()
    |> Enum.flat_map(&(asked(&1, fn -> &1.missing(site_id, language, limit) end) || []))
  end

  @doc "Whether anything of the store is counted."
  @spec any?(String.t()) :: boolean()
  def any?(site_id), do: sources(site_id) != []

  defp sources(site_id),
    do: Texts |> Plugins.all(site_id) |> Enum.sort_by(& &1.__contract_values__().order)

  defp asked(plugin, fun) do
    fun.()
  catch
    kind, reason ->
      Failure.log("The texts of #{inspect(plugin)}", kind, reason, __STACKTRACE__)
      nil
  end
end
