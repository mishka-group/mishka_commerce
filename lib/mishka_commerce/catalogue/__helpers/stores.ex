# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Helpers.Stores do
  @moduledoc """
  What a list that shows the rows of many stores needs to know of each: its currency, and whether its stock is kept in
  one place. One query each, whatever the number of stores. They read as the system: neither is a secret.
  """

  require Ash.Query

  alias MishkaCommerce.Money
  alias MishkaCommerce.Stock.Location
  alias MishkaCommerce.Store.StoreProfile

  @facts [:currency, :weight_unit, :home_country]
  @every_store %{shared: %{private: %{multitenancy: :bypass_all}}}

  @doc "The currency each of the stores charges in. A site that is no store is left out."
  @spec currencies([String.t()]) :: %{String.t() => String.t()}
  def currencies(site_ids),
    do: site_ids |> facts() |> Map.new(fn {id, %{currency: currency}} -> {id, currency} end)

  @doc "The currency, the unit of weight and the home country of each of the stores."
  @spec facts([String.t()]) :: %{String.t() => %{atom() => term()}}
  def facts(site_ids) do
    StoreProfile
    |> Ash.Query.set_context(@every_store)
    |> Ash.Query.filter(site_id in ^Enum.uniq(site_ids))
    |> Ash.Query.select([:site_id | @facts])
    |> Ash.read!(authorize?: false)
    |> Map.new(&{&1.site_id, Map.take(&1, @facts)})
  end

  @doc "The stores among these that keep their stock in more than one place."
  @spec with_places([String.t()]) :: MapSet.t(String.t())
  def with_places(site_ids) do
    Location
    |> Ash.Query.set_context(@every_store)
    |> Ash.Query.filter(site_id in ^Enum.uniq(site_ids) and active and not main)
    |> Ash.Query.select([:site_id])
    |> Ash.read!(authorize?: false)
    |> MapSet.new(& &1.site_id)
  end

  @doc "The amount as money, or nothing while there is no price or no currency."
  @spec money(integer() | nil, String.t() | nil) :: Money.t() | nil
  def money(minor, currency) when is_integer(minor) and is_binary(currency),
    do: %Money{minor: minor, currency: currency}

  def money(_minor, _currency), do: nil
end
