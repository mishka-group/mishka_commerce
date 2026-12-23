# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.Contents do
  @moduledoc """
  What is in a collection kept by hand, written with the collection's row held (`MishkaCommerce.Catalogue.Helpers.Held`):

    * `way: :add` puts the products `product_ids` in, at the end or at the place `at`, in the order they are given. One that is
      in it already stays where it is, an archived one is refused and so is one of another store;
    * `way: :take_out` takes `product_id` out;
    * `way: :place` moves `product_id` to the place `to`, counted from 0.

  Only the places between the old one and the new one are written, so a long list moves as fast as a short one.

  Telemetry: `[:mishka_cms, :commerce_catalogue, :collection_filled]` with `%{added: count}` and `%{site_id:}`.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Catalogue.{CollectionItem, Product}
  alias MishkaCommerce.Catalogue.Helpers.Held

  @filled [:mishka_cms, :commerce_catalogue, :collection_filled]

  @impl true
  def change(%{action_type: :create} = changeset, [way: :add], _context) do
    ids = Changeset.get_argument(changeset, :product_ids) || []

    if ids == [] or Changeset.get_attribute(changeset, :kind) == :rule,
      do: changeset,
      else: Changeset.after_action(changeset, &written(&1, &2, :add))
  end

  def change(changeset, [way: way], _context) do
    changeset
    |> Changeset.before_action(&Held.of(&1, :hand))
    |> Changeset.after_action(&written(&1, &2, way))
  end

  defp written(changeset, collection, :add) do
    ids = changeset |> Changeset.get_argument(:product_ids) |> Enum.uniq()

    with :ok <- of_the_store(ids, collection) do
      new = ids -- held(ids, collection)
      put_at(new, at(changeset, collection), collection)

      :telemetry.execute(@filled, %{added: length(new)}, %{site_id: collection.site_id})
      {:ok, collection}
    end
  end

  defp written(changeset, collection, :take_out) do
    changeset
    |> Changeset.get_argument(:product_id)
    |> item(collection)
    |> destroyed(collection)

    {:ok, collection}
  end

  defp written(changeset, collection, :place) do
    case changeset |> Changeset.get_argument(:product_id) |> item(collection) do
      nil ->
        message = dgettext_noop("errors", "is not in this collection any more")
        {:error, field: :product_id, message: message}

      item ->
        moved(item, there(Changeset.get_argument(changeset, :to), collection), collection)
        {:ok, collection}
    end
  end

  defp of_the_store(ids, %{site_id: site_id}) do
    found =
      Product
      |> Ash.Query.filter(id in ^ids and status != :archived)
      |> Ash.count!(tenant: site_id, authorize?: false)

    if found == length(ids) do
      :ok
    else
      message = dgettext_noop("errors", "has a product that is archived or not of this store")
      {:error, field: :product_ids, message: message}
    end
  end

  defp items(%{id: id, site_id: site_id}) do
    CollectionItem
    |> Ash.Query.for_read(:read, %{}, tenant: site_id, authorize?: false)
    |> Ash.Query.filter(collection_id == ^id)
  end

  defp held(ids, collection) do
    collection
    |> items()
    |> Ash.Query.filter(product_id in ^ids)
    |> Ash.read!()
    |> Enum.map(& &1.product_id)
  end

  defp item(product_id, collection),
    do: collection |> items() |> Ash.Query.filter(product_id == ^product_id) |> Ash.read_one!()

  defp there(to, collection) do
    in_order = collection |> items() |> Ash.Query.sort(position: :asc)

    [found] =
      case in_order |> Ash.Query.offset(to) |> Ash.Query.limit(1) |> Ash.read!() do
        [] ->
          collection
          |> items()
          |> Ash.Query.sort(position: :desc)
          |> Ash.Query.limit(1)
          |> Ash.read!()

        found ->
          found
      end

    found.position
  end

  defp at(changeset, collection) do
    last = collection |> items() |> Ash.max!(:position) || 0
    at = Changeset.get_argument(changeset, :at)

    if is_nil(at) or at >= Ash.count!(items(collection)),
      do: last + 1,
      else: there(at, collection)
  end

  defp put_at([], _position, _collection), do: :ok

  defp put_at(ids, position, %{id: id} = collection) do
    collection
    |> items()
    |> Ash.Query.filter(position >= ^position)
    |> shift(length(ids), collection)

    ids
    |> Enum.with_index(position)
    |> Enum.map(fn {product_id, position} ->
      %{collection_id: id, product_id: product_id, position: position}
    end)
    |> Ash.bulk_create!(CollectionItem, :system_add, system(collection))
  end

  defp moved(%{position: same}, same, _collection), do: :ok

  defp moved(%{position: from} = item, to, collection) do
    if to > from,
      do:
        collection
        |> items()
        |> Ash.Query.filter(position > ^from and position <= ^to)
        |> shift(-1, collection),
      else:
        collection
        |> items()
        |> Ash.Query.filter(position >= ^to and position < ^from)
        |> shift(1, collection)

    item
    |> Changeset.for_update(:system_move, %{position: to}, system(collection))
    |> Ash.update!()
  end

  defp shift(query, by, collection) do
    Ash.bulk_update!(query, :system_shift, %{by: by}, [strategy: [:atomic]] ++ system(collection))
  end

  defp destroyed(nil, _collection), do: :ok

  defp destroyed(item, collection),
    do: Ash.destroy!(item, [action: :system_take_out] ++ system(collection))

  defp system(%{site_id: site_id}), do: [tenant: site_id, authorize?: false]
end
