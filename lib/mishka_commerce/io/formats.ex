# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Formats do
  @moduledoc "CSV and JSON for every store, and the formats its plugins add (`MishkaCommerce.Plugin.IoFormat`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Plugin.IoFormat
  alias MishkaCommerce.Plugins

  @doc "`{label, key}` of each format an export of the store can have."
  @spec choices(String.t() | nil) :: [{String.t(), String.t()}]
  def choices(site_id),
    do: for(info <- Plugins.infos(IoFormat, site_id), do: {info.label, info.key})

  @doc "The format `key`, when it is on for the store."
  @spec fetch(String.t(), String.t()) :: {:ok, module()} | :error
  def fetch(key, site_id), do: Plugins.fetch(IoFormat, key, site_id)

  @doc "What the format says of its files: `:extension` and `:content_type`."
  @spec facts(module()) :: map()
  def facts(format), do: format.__contract_values__()

  @doc "The key of the format a file of that name has, of those that can be read."
  @spec of_file(String.t() | nil, String.t()) :: {:ok, String.t()} | :error
  def of_file(nil, _site_id), do: :error

  def of_file(name, site_id) do
    extension = name |> Path.extname() |> String.trim_leading(".") |> String.downcase()

    case Enum.find(readable(site_id), &(facts(&1).extension == extension)) do
      nil -> :error
      format -> {:ok, facts(format).key}
    end
  end

  @doc "The sentence for a file of no known format."
  @spec unknown(String.t()) :: String.t()
  def unknown(site_id) do
    names = for format <- readable(site_id), do: "." <> facts(format).extension

    dgettext("errors", "is not a file this store can read. It takes {$names}",
      names: Localized.list(names, list_style: :or)
    )
  end

  defp readable(site_id) do
    IoFormat
    |> Plugins.all(site_id)
    |> Enum.filter(&(Code.ensure_loaded?(&1) and function_exported?(&1, :read, 1)))
  end
end
