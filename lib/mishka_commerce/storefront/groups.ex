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

  A collection has no photo of its own, so it borrows one of its products (`MishkaCommerce.Catalogue.Collections.faces/3`). The
  pictures of any number of collections cost the same few queries.
  """

  require Ash.Query

  alias MishkaCommerce.Catalogue.{Collection, Collections, Product}
  alias MishkaCommerce.Catalogue.Helpers.CollectionWords
  alias MishkaCommerce.Storefront.{Address, Items, Look, Shown, Visitor}

  @typedoc "A collection as the shop shows it, with its `photo` from `pictured/2` alone."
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
  @spec menu(Visitor.t()) :: [t()]
  def menu(%Visitor{} = visitor) do
    visitor
    |> Visitor.scope()
    |> MishkaCommerce.public_menu_collections!()
    |> Enum.map(&said(&1, visitor))
  end

  @doc "Up to `how_many` collections: those of the `:menu`, of the `:home` page, or `:all`."
  @spec few(Visitor.t(), :menu | :home | :all, pos_integer()) :: [t()]
  def few(%Visitor{} = visitor, :menu, how_many), do: visitor |> menu() |> Enum.take(how_many)

  def few(%Visitor{} = visitor, which, how_many) do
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

  @doc "The same collections, each with the photo of a product in it, nil when it holds none this visitor may see."
  @spec pictured([t()], Visitor.t()) :: [t()]
  def pictured([], _visitor), do: []

  def pictured(groups, %{site_id: site_id, language: language} = visitor) do
    faces = groups |> Enum.map(& &1.row) |> Collections.faces(site_id, language)
    photos = photos(Map.values(faces), visitor)

    for %{id: id, name: name} = group <- groups,
        do: Map.put(group, :photo, Look.picture(photos[faces[id]] || [], nil, name))
  end

  defp photos(product_ids, visitor) do
    Product
    |> Ash.Query.for_read(:public_read, %{}, Visitor.scope(visitor))
    |> Ash.Query.filter(id in ^product_ids)
    |> Ash.Query.load(Items.first_photo())
    |> Ash.read!()
    |> Shown.keep(visitor)
    |> Map.new(&{&1.id, &1.public_photos})
  end
end
