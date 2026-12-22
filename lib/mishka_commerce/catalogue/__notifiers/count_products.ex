# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Notifiers.CountProducts do
  @moduledoc """
  Keeps the number beside "Products" in the admin menu: the live products of the store, the same number as the "Live" tab.
  After a product is made, deleted or changes its status, its store is counted once, after the commit, and the number is
  put in `MishkaCmsCore.Sidebar.Counts`. A master on All stores reads the sum of every store's.

  The numbers live in this node's memory, so the scheduled action `:system_count_live` of
  `MishkaCommerce.Catalogue.Product` fills them for every store once a node starts (`count_all/0`).

  ## Telemetry

  `[:mishka_cms, :commerce_catalogue, :live_counted]` after a store is counted, with `:site_id`; measurement `:products`.
  """

  use Ash.Notifier

  require Ash.Query

  alias Ash.Changeset
  alias Ash.Notifier.Notification
  alias MishkaCmsCore.Sidebar.Counts
  alias MishkaCommerce.Catalogue.Product

  @key "commerce.products"

  @impl true
  def notify(%Notification{action: %{type: type}, data: %{site_id: site_id}} = notification)
      when is_binary(site_id) do
    if type == :destroy or Changeset.changing_attribute?(notification.changeset, :status),
      do: count(site_id)

    :ok
  end

  def notify(_another), do: :ok

  @doc "The key of the count in `MishkaCmsCore.Sidebar.Counts`."
  @spec key() :: String.t()
  def key, do: @key

  @doc "Counts the live products of every store in one read. Returns the numbers by store."
  @spec count_all() :: %{String.t() => pos_integer()}
  def count_all do
    Product
    |> live()
    |> Ash.Query.set_context(%{shared: %{private: %{multitenancy: :bypass_all}}})
    |> Ash.Query.select([:site_id])
    |> Ash.stream!(authorize?: false, batch_size: 1_000)
    |> Enum.frequencies_by(& &1.site_id)
    |> tap(&Enum.each(&1, fn {site_id, products} -> put(site_id, products) end))
  end

  @doc "Counts the live products of `site_id` and puts the number beside the menu entry."
  @spec count(String.t()) :: non_neg_integer()
  def count(site_id) do
    products = Product |> live() |> Ash.count!(tenant: site_id, authorize?: false)
    put(site_id, products)
    products
  end

  defp live(query), do: Ash.Query.filter(query, status == :live)

  defp put(site_id, products) do
    Counts.put(@key, products, :plain, site_id)

    :telemetry.execute(
      [:mishka_cms, :commerce_catalogue, :live_counted],
      %{products: products},
      %{
        site_id: site_id
      }
    )
  end
end
