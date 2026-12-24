# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Lists do
  @moduledoc """
  The lists a store takes out as a file and brings in from one, each with its own map (`MishkaCommerce.Io.Mapping`):

      {:ok, map} = Lists.fetch("products")

  A list is named by its page: `"products"`, `"customers"`. Who may open the page may take the rows out and bring them in, and that is
  asked again when the run reads or writes, each time as the person who asked for it (`MishkaCommerce.Io.Running`).
  """

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Io.Maps

  @maps [
    Maps.Products,
    Maps.Collections,
    Maps.Stock,
    Maps.Customers,
    Maps.Orders,
    Maps.Parcels,
    Maps.Discounts,
    Maps.Fields,
    Maps.Rules
  ]

  @doc "The keys of the lists, in the order an empty store takes them in."
  @spec keys() :: [String.t()]
  def keys, do: Enum.map(@maps, & &1.key())

  @doc "The map of the list `key`."
  @spec fetch(String.t()) :: {:ok, module()} | :error
  def fetch(key) do
    case Enum.find(@maps, &(&1.key() == key)) do
      nil -> :error
      map -> {:ok, map}
    end
  end

  @doc "The map of the list `key`, which is one."
  @spec fetch!(String.t()) :: module()
  def fetch!(key) do
    {:ok, map} = fetch(key)
    map
  end

  @doc "The permissions of every list, one of which opens the page of the runs."
  @spec permissions() :: [String.t()]
  def permissions, do: @maps |> Enum.flat_map(& &1.permissions()) |> Enum.uniq()

  @doc "The keys of the lists `person` may open."
  @spec open_to(map()) :: [String.t()]
  def open_to(person), do: for(map <- @maps, open_to?(map, person), do: map.key())

  @doc "Whether `person` may open the list of `map`."
  @spec open_to?(module(), map()) :: boolean()
  def open_to?(map, person),
    do: AccessPermissions.match?(person, %{}, permissions: map.permissions())

  @doc "Whether rows of the list can be brought in, and not only taken out."
  @spec imports?(module()) :: boolean()
  def imports?(map) do
    Code.ensure_loaded!(map)
    function_exported?(map, :write, 3)
  end

  @doc "The words and the name of each column of the list, as the form offers them."
  @spec columns(module(), String.t() | nil) :: [{String.t(), String.t()}]
  def columns(map, site_id),
    do: for(column <- map.columns(site_id), do: {column.label, column.name})
end
