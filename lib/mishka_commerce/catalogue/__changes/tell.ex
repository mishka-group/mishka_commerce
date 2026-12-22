# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.Tell do
  @moduledoc """
  Tells the plugins what happened to a product, after commit: `event:` is `:created`, `:updated`,
  `:published` or `:deleted`, and the payload `%{product: product}`. On a variant it tells of its product.
  The sets whose price followed are told of as updated.
  """

  use Ash.Resource.Change

  require Ash.Query

  alias MishkaCommerce.Catalogue.{Product, Variant}
  alias MishkaCommerce.{Events, PluginRun}

  @impl true
  def init(opts) do
    case opts[:event] in [:created, :updated, :published, :deleted] do
      true -> {:ok, opts}
      false -> {:error, "Tell needs the :event that happened"}
    end
  end

  @impl true
  def change(changeset, opts, _context) do
    Ash.Changeset.after_transaction(changeset, fn _changeset, result ->
      with {:ok, record} <- result, do: told(record, opts[:event])
      result
    end)
  end

  defp told(%Product{} = product, event) do
    tell(event, product)
    others(product, [])
  end

  defp told(%Variant{} = variant, _event), do: others(variant, [variant.product_id])

  defp others(%{site_id: site_id} = record, ids) do
    case ids ++ (Ash.Resource.get_metadata(record, :followed) || []) do
      [] ->
        :ok

      ids ->
        Product
        |> Ash.Query.filter(id in ^ids)
        |> Ash.read!(tenant: site_id, authorize?: false)
        |> Enum.each(&tell(:updated, &1))
    end
  end

  defp tell(event, product),
    do: PluginRun.tell(event(event), %{product: product}, product.site_id)

  defp event(:created), do: Events.product_created()
  defp event(:updated), do: Events.product_updated()
  defp event(:published), do: Events.product_published()
  defp event(:deleted), do: Events.product_deleted()
end
