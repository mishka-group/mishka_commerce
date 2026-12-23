# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.SearchSources do
  @moduledoc "Asks the plugins that search by themselves (`MishkaCommerce.Plugin.SearchSource`), each in its order."

  alias MishkaCommerce.{Failure, PluginRun, Plugins}
  alias MishkaCommerce.Plugin.SearchSource
  alias MishkaCommerce.Storefront.Visitor

  @limit 1_000
  @most 1_000

  @doc "How long one may take, in milliseconds."
  @spec limit() :: pos_integer()
  def limit, do: @limit

  @doc "The ids the first plugin found that knows the search, or `:none`."
  @spec find(String.t(), Visitor.t()) :: {:ok, [String.t()]} | :none
  def find(words, %{site_id: site_id, language: language}) do
    asked = %{words: words, language: language, limit: @most}

    SearchSource
    |> Plugins.all(site_id)
    |> Enum.find_value(:none, &answer(&1, asked, site_id))
  end

  defp answer(plugin, asked, site_id) do
    task =
      Task.Supervisor.async_nolink(PluginRun.supervisor(), fn ->
        Failure.guarded(plugin, :search, [asked, site_id])
      end)

    case Task.yield(task, @limit) || Task.shutdown(task, :brutal_kill) do
      {:ok, {:ok, {:ok, ids}}} when is_list(ids) ->
        known = ids |> Enum.flat_map(&id/1) |> Enum.take(@most)
        {:ok, known}

      _passed_failed_or_late ->
        nil
    end
  end

  defp id(id) do
    case Ecto.UUID.cast(id) do
      {:ok, id} -> [id]
      :error -> []
    end
  end
end
