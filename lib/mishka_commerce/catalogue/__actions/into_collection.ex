# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Actions.IntoCollection do
  @moduledoc """
  What the forms over a collection do (`does: :products` or `:rules`): the action of the collection, as the person who sent the
  form, on the collection as that person may read it. The record answered has the collection's name (`called`) and what was new
  to it (`added`), for the page's words and its Undo.
  """

  use Ash.Resource.ManualCreate
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Catalogue.{Collection, CollectionItem}
  alias MishkaCommerce.Helpers.Reader

  @impl true
  def create(%{attributes: asked, resource: form}, opts, %{actor: actor}) do
    with {:ok, collection} <- collection(asked.collection_id, actor),
         by = Reader.acting(actor, collection.site_id),
         added = added(opts[:does], collection, asked),
         {:ok, _collection} <- run(opts[:does], collection, asked, by) do
      {:ok,
       struct(
         form,
         Map.merge(asked, %{id: Ash.UUID.generate(), called: collection.name, added: added})
       )}
    end
  end

  defp collection(id, %{site_id: site_id} = actor) do
    Collection
    |> Ash.Query.for_read(Reader.action(site_id, :list, :master_list), %{}, Reader.opts(actor))
    |> Ash.Query.filter(id == ^id)
    |> Ash.read_one()
    |> case do
      {:ok, nil} ->
        message = dgettext_noop("errors", "is gone")
        {:error, InvalidAttribute.exception(field: :collection_id, message: message)}

      answer ->
        answer
    end
  end

  defp added(:rules, _collection, %{rules: rules}), do: rules

  defp added(:products, %{id: id, site_id: site_id}, %{product_ids: product_ids}) do
    held =
      CollectionItem
      |> Ash.Query.filter(collection_id == ^id and product_id in ^product_ids)
      |> Ash.Query.select([:product_id])
      |> Ash.read!(tenant: site_id, authorize?: false)

    Enum.uniq(product_ids) -- Enum.map(held, & &1.product_id)
  end

  defp run(:products, collection, %{product_ids: ids}, by),
    do: MishkaCommerce.add_to_collection(collection, ids, by)

  defp run(:rules, collection, %{rules: rules}, by),
    do: MishkaCommerce.add_collection_rule(collection, rules, by)
end
