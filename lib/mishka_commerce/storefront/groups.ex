# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Groups do
  @moduledoc """
  The collections of a store as its shop shows them: the one of a page, and those a block or the bar of the shop leads to. Each
  is read under the visitor's own policies, so a hidden one, a deleted one and one of another store are never there, and none
  says its rules.

      Groups.at(visitor, "under-40")
      #=> %{id: "…", slug: "under-40", name: "Under $40", note: "Small gifts.", href: "/shop/c/under-40", row: %Collection{}}

  Its words are those of the visitor's language, and the main ones where the seller wrote none
  (`MishkaCommerce.Catalogue.Helpers.CollectionWords`). The products of one are a list like any other
  (`MishkaCommerce.Storefront.Listing`, `collection:`).

  ## Its picture

  A collection has no photo of its own, so it borrows one of its products: the first by hand, the newest of one a rule fills.
  The order of such a one may weigh every product of the store, which a picture is not worth.
  """

  require Ash.Query

  alias MishkaCommerce.Catalogue.{Collection, Product}
  alias MishkaCommerce.Catalogue.Helpers.CollectionWords
  alias MishkaCommerce.Storefront.{Address, Items, Look, Shown, Visitor}

  @typedoc "A collection as the shop shows it, with its `photo` from `few/3` alone."
  @type t :: %{
          required(:id) => String.t(),
          required(:slug) => String.t(),
          required(:name) => String.t(),
          required(:note) => String.t() | nil,
          required(:href) => String.t() | nil,
          required(:row) => Collection.t(),
          optional(:photo) => Look.picture() | nil
        }

  @doc "The collection at `slug`, nil when this visitor has none there."
  @spec at(Visitor.t(), term()) :: t() | nil
  def at(%Visitor{} = visitor, slug) when is_binary(slug) and slug != "" do
    case MishkaCommerce.public_collection(slug, Visitor.scope(visitor)) do
      {:ok, %Collection{} = row} -> said(row, visitor)
      _not_there -> nil
    end
  end

  def at(_visitor, _slug), do: nil

  @doc "The collections of the menu, in their order there."
  @spec menu(Visitor.t(), pos_integer()) :: [t()]
  def menu(%Visitor{} = visitor, how_many) do
    visitor
    |> Visitor.scope()
    |> MishkaCommerce.public_menu_collections!()
    |> Enum.take(how_many)
    |> Enum.map(&said(&1, visitor))
  end

  @doc "Up to `how_many` collections with a picture each: those of the `:menu`, of the `:home` page, or `:all`."
  @spec few(Visitor.t(), :menu | :home | :all, pos_integer()) :: [t()]
  def few(%Visitor{} = visitor, which, how_many) do
    for group <- which(visitor, which, how_many),
        do: Map.put(group, :photo, photo(group, visitor))
  end

  defp which(visitor, :menu, how_many), do: menu(visitor, how_many)

  defp which(visitor, which, how_many) do
    Collection
    |> Ash.Query.for_read(:public_read, %{}, Visitor.scope(visitor))
    |> of(which)
    |> Ash.Query.limit(how_many)
    |> Ash.read!()
    |> Enum.map(&said(&1, visitor))
  end

  defp of(query, :home), do: Ash.Query.filter(query, on_home)
  defp of(query, :all), do: query

  defp said(%{id: id, slug: slug} = row, %{language: language} = visitor) do
    row
    |> CollectionWords.in_language(language)
    |> Map.merge(%{id: id, slug: slug, href: Address.collection(visitor, slug), row: row})
  end

  @doc "The photo of a product in it, nil when it holds none this visitor may see."
  @spec photo(t(), Visitor.t()) :: Look.picture() | nil
  def photo(%{row: %{kind: kind}, slug: slug, name: name}, %{language: language} = visitor) do
    Product
    |> Ash.Query.for_read(
      :public_in_collection,
      %{slug: slug, language: language},
      Visitor.scope(visitor)
    )
    |> newest(kind)
    |> Ash.Query.load(Items.first_photo())
    |> Ash.Query.limit(1)
    |> Ash.read!()
    |> Shown.keep(visitor)
    |> case do
      [%{public_photos: photos}] -> Look.picture(photos, nil, name)
      [] -> nil
    end
  end

  defp newest(query, :hand), do: query

  defp newest(query, :rule),
    do: query |> Ash.Query.unset(:sort) |> Ash.Query.sort(published_at: :desc_nils_last, id: :asc)
end
