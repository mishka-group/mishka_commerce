# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Sources do
  @moduledoc "Where a store brings rows in from beside a file and a link: its plugins (`MishkaCommerce.Plugin.IoSource`)."

  alias MishkaCommerce.{Failure, Plugins}
  alias MishkaCommerce.Plugin.IoSource

  @doc "`{label, key}` of each source that has rows for `list`."
  @spec choices(String.t(), String.t() | nil) :: [{String.t(), String.t()}]
  def choices(list, site_id) do
    for info <- Plugins.infos(IoSource, site_id),
        {:ok, _plugin} <- [fetch(info.key, list, site_id)],
        do: {info.label, info.key}
  end

  @doc "The source `key`, when it is on for the store and has rows for `list`."
  @spec fetch(String.t(), String.t(), String.t() | nil) :: {:ok, module()} | :error
  def fetch(key, list, site_id) do
    with {:ok, plugin} <- Plugins.fetch(IoSource, key, site_id),
         {:ok, lists} when is_list(lists) <- Failure.guarded(plugin, :lists, []),
         true <- list in lists do
      {:ok, plugin}
    else
      _not_there -> :error
    end
  end
end
