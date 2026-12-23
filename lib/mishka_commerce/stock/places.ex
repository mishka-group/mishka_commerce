# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Places do
  @moduledoc """
  The places of a store as the stock's own writes need them. The Shop is there from the first call: a store
  made before this area, or in a test, gets its Shop when the first unit needs it.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Stock.Location

  @most 6

  @doc "The most places a store has, the Shop among them."
  @spec most() :: pos_integer()
  def most, do: @most

  @doc "The Shop of the store, made when it has none."
  @spec main(String.t()) :: Location.t()
  def main(site_id) do
    Location
    |> Ash.Query.filter(main)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> case do
      nil -> make(site_id)
      %Location{} = main -> main
    end
  end

  @doc "Whether `id` is a place of the store that is in use. With no id it is the Shop."
  @spec of_store?(String.t() | nil, String.t()) :: boolean()
  def of_store?(nil, _site_id), do: true

  def of_store?(id, site_id) do
    Location
    |> Ash.Query.filter(id == ^id and active)
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end

  @doc "The store of the place `id`, for a master who counts it from All stores."
  @spec store_of(String.t()) :: String.t() | nil
  def store_of(id) do
    Location
    |> Reader.over(nil)
    |> Ash.Query.filter(id == ^id and active)
    |> Ash.read_one!(authorize?: false)
    |> case do
      nil -> nil
      %Location{site_id: site_id} -> site_id
    end
  end

  defp make(site_id) do
    Location
    |> Ash.Changeset.for_create(:system_main, %{name: gettext("Shop")},
      tenant: site_id,
      authorize?: false
    )
    |> Ash.create!()
  end
end
