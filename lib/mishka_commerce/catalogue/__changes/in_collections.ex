# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.InCollections do
  @moduledoc """
  Puts a product in the collections `collection_ids` of its store and takes it out of the others, with the save of the product
  and as the person who saves. Only collections kept by hand are touched: a rule decides for itself. Without the argument
  nothing changes, and a collection the product stays in keeps its place there.

  The collections are taken one after the other by their id, so two products saved at once never wait for each other.
  """

  use Ash.Resource.Change

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Catalogue.Collection

  @impl true
  def change(changeset, _opts, context) do
    case Changeset.fetch_argument(changeset, :collection_ids) do
      {:ok, ids} when is_list(ids) ->
        Changeset.after_action(changeset, fn _changeset, product ->
          written(product, ids, Ash.Context.to_opts(context))
        end)

      _not_said ->
        changeset
    end
  end

  defp written(%{id: id, site_id: site_id} = product, ids, opts) do
    opts = Keyword.put(opts, :tenant, site_id)

    Collection
    |> Ash.Query.for_read(:list, %{}, opts)
    |> Ash.Query.filter(kind == :hand)
    |> Ash.Query.sort(:id)
    |> Ash.Query.load(holds: %{product_id: id})
    |> Ash.read!()
    |> Enum.reduce_while({:ok, product}, fn collection, saved ->
      case step(collection, collection.id in ids, id, opts) do
        {:error, error} -> {:halt, {:error, error}}
        _done -> {:cont, saved}
      end
    end)
  end

  defp step(%{holds: same}, same, _id, _opts), do: :ok

  defp step(collection, true, id, opts),
    do: MishkaCommerce.add_to_collection(collection, [id], opts)

  defp step(collection, false, id, opts),
    do: MishkaCommerce.take_from_collection(collection, id, opts)
end
